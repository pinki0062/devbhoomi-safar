import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { isAllowedOrigin, isExpired, isValidRequestId, readProviderJson, normalizePhone, parseAllowedOrigins, isValidConsumeCandidate, fetchWithTimeout, getStatusRequestId, readRequestJson } from "./security.ts";

const BASE = "https://api.nacaller.com/api/verify";
function responseHeaders(req: Request): Headers {
  const headers = new Headers({
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Content-Type": "application/json",
    "Vary": "Origin",
  });
  const origin = req.headers.get("origin");
  const allowlist = parseAllowedOrigins(Deno.env.get("NACALLER_ALLOWED_ORIGINS"));
  if (origin && isAllowedOrigin(origin, allowlist)) headers.set("Access-Control-Allow-Origin", origin);
  return headers;
}
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: responseHeaders(req) });


async function getClientIpHash(req: Request): Promise<string | null> {
  // Trust only the platform-provided Cloudflare client-IP header.
  // The first X-Forwarded-For value can be supplied by a caller on some proxy paths.
  // If the trusted header is unavailable, retain phone-based limits and skip IP limits.
  const forwarded = req.headers.get("cf-connecting-ip")?.trim() || "";
  if (!forwarded || forwarded.length > 64) return null;
  const secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secret) return null;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const digest = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(forwarded));
  return Array.from(new Uint8Array(digest)).map(value => value.toString(16).padStart(2, "0")).join("");
}

async function api(path: string, method: string, body?: unknown) {
  const key = Deno.env.get("NACALLER_API_KEY");
  if (!key) throw new Error("NaCaller is not configured on the server.");
  const response = await fetchWithTimeout(BASE + path, {
    method,
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    ...(body ? { body: JSON.stringify(body) } : {}),
  }, 8000);

  const data = await readProviderJson(response);
  if (!response.ok) {
    const status = [400, 401, 402, 404, 410, 429].includes(response.status) ? response.status : 502;
    throw Object.assign(new Error("NaCaller verification failed."), { status });
  }
  return data;
}
function getDb() {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) throw new Error("Verification storage is not configured.");
  return createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
}


async function auditOtpEvent(db: ReturnType<typeof getDb>, phone: string, method: string, eventType: string, providerStatus?: number) {
  try {
    const secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!secret) return;
    const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
    const digest = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(phone));
    const phoneHash = Array.from(new Uint8Array(digest)).map(v => v.toString(16).padStart(2, "0")).join("");
    await db.from("otp_verification_events").insert({
      phone_hash: phoneHash,
      method: ["missed_call", "voice", "sms"].includes(method) ? method : "unknown",
      event_type: eventType,
      ...(Number.isInteger(providerStatus) ? { provider_status: providerStatus } : {}),
    });
  } catch {
    console.error("OTP audit event could not be stored.");
  }
}

async function issueVerifiedPhoneLoginLink(db: ReturnType<typeof getDb>, phone: string) {
  const e164 = `+91${phone}`;
  const alias = `phone-${phone}@login.devbhoomisafar.invalid`;
  const { data: matches, error: lookupError } = await db.rpc("nacaller_lookup_auth_user", { p_phone: phone });
  if (lookupError) throw Object.assign(new Error("Could not safely resolve the verified account."), { status: 503 });
  const rows = Array.isArray(matches) ? matches : [];
  if (rows.length > 1) throw Object.assign(new Error("More than one account matches this verified phone."), { status: 409 });

  let loginEmail = alias;
  if (rows.length === 0) {
    const { error } = await db.auth.admin.createUser({
      email: alias,
      email_confirm: true,
      phone: e164,
      phone_confirm: true,
    });
    if (error) throw Object.assign(new Error("Could not create the verified account."), { status: 409 });
  } else {
    const account = rows[0] as {
      user_id: string;
      email: string | null;
      user_phone: string | null;
      email_confirmed_at: string | null;
      is_admin: boolean;
    };
    if (account.is_admin) throw Object.assign(new Error("Admin accounts must use the separate Admin sign-in."), { status: 403 });

    // Keep a real, already-confirmed contact email. An unconfirmed or missing email
    // is replaced with a non-deliverable phone alias; preserve any previous contact email in profiles.
    loginEmail = account.email && account.email_confirmed_at ? account.email : alias;
    if (account.email && !account.email_confirmed_at) {
      const { data: profile } = await db.from("profiles")
        .select("email").eq("id", account.user_id).maybeSingle();
      if (!profile?.email) {
        const { error: profileEmailError } = await db.from("profiles")
          .upsert({ id: account.user_id, email: account.email }, { onConflict: "id" });
        if (profileEmailError) throw Object.assign(new Error("Could not preserve the existing contact email."), { status: 503 });
      }
    }
    const attributes: Record<string, unknown> = {};
    if (account.user_phone !== e164) {
      attributes.phone = e164;
      attributes.phone_confirm = true;
    }
    if (loginEmail !== account.email) {
      attributes.email = loginEmail;
      attributes.email_confirm = true;
    }
    if (Object.keys(attributes).length > 0) {
      const { error } = await db.auth.admin.updateUserById(account.user_id, attributes);
      if (error) throw Object.assign(new Error("Could not safely update the verified account."), { status: 409 });
    }
  }

  const { data: link, error: linkError } = await db.auth.admin.generateLink({
    type: "magiclink",
    email: loginEmail,
  });
  const tokenHash = link?.properties?.hashed_token;
  if (linkError || typeof tokenHash !== "string" || tokenHash.length < 20) {
    throw Object.assign(new Error("Could not create a one-time login session."), { status: 503 });
  }
  return { token_hash: tokenHash, type: "magiclink" as const };
}
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const allowlist = parseAllowedOrigins(Deno.env.get("NACALLER_ALLOWED_ORIGINS"));
  // Browser-origin allowlisting is defense-in-depth, not caller authentication.
  // Native app requests normally have no Origin header and are handled without ACAO.
  if (!isAllowedOrigin(origin, allowlist)) {
    return new Response(JSON.stringify({ error: "Origin not allowed." }), {
      status: 403,
      headers: { "Content-Type": "application/json", "Vary": "Origin" },
    });
  }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: responseHeaders(req) });
  }
  try {
    if (req.method !== "GET" && req.method !== "POST") {
      return json(req, { error: "Method not allowed." }, 405);
    }
    const url = new URL(req.url);
    const body = req.method === "POST" ? await readRequestJson(req, 8_192) : {};
    const action = req.method === "GET" ? "status" : body.action;
    const db = getDb();
    if (action === "start" || action === "voice") {
      const phone = normalizePhone(body.phone);
      if (!phone) return json(req, { error: "Enter a valid 10-digit Indian mobile number." }, 400);
      const ipHash = await getClientIpHash(req);
      const { data: allowed, error: limitError } = await db.rpc("nacaller_allow_start_v2", {
        p_phone: phone,
        p_ip_hash: ipHash,
      });
      if (limitError) throw new Error("Could not verify request limits. Please try again.");
      const isVoice = action === "voice";
      const method = isVoice ? "voice" : "missed_call";
      if (allowed !== true) {
        await auditOtpEvent(db, phone, method, "rate_limited", 429);
        return json(req, { error: "इस मोबाइल नंबर से 15 मिनट में अधिकतम 3 verification requests की अनुमति है। कृपया बाद में कोशिश करें।" }, 429);
      }
      await auditOtpEvent(db, phone, method, "request_started");
      let data: any;
      try {
        data = await api("/start", "POST", {
          phone, reference: phone, ...(isVoice ? { method: "voice", language: body.language === "hi" || body.language === "te" ? body.language : "en" } : {}),
        });
      } catch (providerError) {
        await auditOtpEvent(db, phone, method, "provider_failed", Number((providerError as any)?.status) || 502);
        throw providerError;
      }
      const requestId = isVoice ? data.id : data.requestId;
      if (!isValidRequestId(requestId)) return json(req, { error: "NaCaller returned an invalid verification request." }, 502);
      const expiresAt = data.expiresAt ?? new Date(Date.now() + (isVoice ? 600 : 300) * 1000).toISOString();
      const { error } = await db.from("nacaller_verifications").insert({
        request_id: requestId, phone, method: isVoice ? "voice" : "missed_call",
        expires_at: expiresAt, status: "pending",
      });
      if (error) throw new Error("Could not save verification request. Please retry.");
      if (isVoice) return json(req, { id: requestId, method: "voice", status: data.status ?? "calling", expiresAt,  });
      return json(req, { requestId, phone, callNumber: data.callNumber, status: data.status ?? "pending", expiresAt, expiresIn: data.expiresIn, instruction: data.instruction });
    }
    if (action === "status") {
      const requestId = getStatusRequestId(req.method, url, body);
      if (!isValidRequestId(requestId)) {
        return json(req, { error: "A valid requestId is required." }, 400);
      }
      const { data: saved, error } = await db.from("nacaller_verifications").select("phone,method,expires_at,used_at").eq("request_id", requestId).maybeSingle();
      if (error || !saved || saved.used_at) return json(req, { error: "Verification request not found or already used." }, 404);
      if (isExpired(saved.expires_at)) {
        await auditOtpEvent(db, saved.phone, saved.method, "expired", 410);
        await db.from("nacaller_verifications").update({ status: "expired" }).eq("request_id", requestId).is("used_at", null);
        return json(req, { error: "Verification request has expired." }, 410);
      }
      let upstream: any;
      try {
        upstream = await api(`/status/${encodeURIComponent(requestId)}`, "GET");
      } catch (providerError) {
        await auditOtpEvent(db, saved.phone, saved.method, "provider_failed", Number((providerError as any)?.status) || 502);
        throw providerError;
      }
      const verified = upstream.verified === true && upstream.phone === saved.phone;
      if (upstream.status === "expired") {
        await auditOtpEvent(db, saved.phone, saved.method, "expired", 410);
        await db.from("nacaller_verifications").update({ status: "expired" }).eq("request_id", requestId).is("used_at", null);
      }
      if (verified) {
        await auditOtpEvent(db, saved.phone, saved.method, "verified");
        await db.from("nacaller_verifications").update({ status: "verified" }).eq("request_id", requestId).is("used_at", null);
      }
      return json(req, { status: verified ? "verified" : (upstream.status === "expired" ? "expired" : "pending"), verified });
    }
    if (action === "check") {
      const { id, code } = body;
      if (!isValidRequestId(id) || typeof code !== "string" || !/^\d{6}$/.test(code)) return json(req, { error: "Enter the 6-digit code." }, 400);
      const { data: saved } = await db.from("nacaller_verifications").select("phone,method,used_at").eq("request_id", id).maybeSingle();
      if (!saved || saved.method !== "voice" || saved.used_at) return json(req, { error: "Voice verification request not found or already used." }, 404);
      const { data: attempts, error: attemptError } = await db.rpc("nacaller_record_voice_attempt", { p_request_id: id });
      if (attemptError) throw new Error("Could not safely record the verification attempt.");
      if (attempts === -1) return json(req, { error: "Too many attempts. Please request another call.", attemptsLeft: 0 }, 429);
      if (attempts === -2 || typeof attempts !== "number") return json(req, { error: "Voice verification request expired or is no longer active." }, 410);
      let result: any;
      try {
        result = await api("/check", "POST", { id, code });
      } catch (checkError) {
        const upstreamStatus = Number((checkError as any)?.status) || 500;
        if (upstreamStatus === 400 || upstreamStatus === 401) {
          await auditOtpEvent(db, saved.phone, saved.method, "wrong_code", upstreamStatus);
          return json(req, {
            verified: false,
            error: (checkError as Error).message || "The code did not match.",
            attemptsLeft: Math.max(0, 5 - attempts)
          }, attempts >= 5 ? 429 : 400);
        }
        if (upstreamStatus === 410) {
          await auditOtpEvent(db, saved.phone, saved.method, "expired", 410);
          await db.from("nacaller_verifications").update({ status: "expired" })
            .eq("request_id", id).is("used_at", null);
          return json(req, { verified: false, error: "Verification code expired. Please request another call.", attemptsLeft: Math.max(0, 5 - attempts) }, 410);
        }
        throw checkError;
      }
      if (result.verified === true && result.phone === saved.phone) {
        await auditOtpEvent(db, saved.phone, saved.method, "verified");
        await db.from("nacaller_verifications").update({ status: "verified" }).eq("request_id", id).is("used_at", null);
        return json(req, { verified: true, id, attemptsLeft: Math.max(0, 5 - attempts) });
      }
      await auditOtpEvent(db, saved.phone, saved.method, "wrong_code", 400);
      return json(req, { verified: false, error: result.error ?? "The code did not match.", attemptsLeft: Math.max(0, 5 - attempts) }, attempts >= 5 ? 429 : 400);
    }
    if (action === "consume") {
      const phone = normalizePhone(body.phone);
      const requestId = body.requestId ?? body.id;
      if (!phone || !isValidRequestId(requestId)) {
        return json(req, { error: "A valid phone and verification request are required." }, 400);
      }
      const { data: saved, error: lookupError } = await db.from("nacaller_verifications")
        .select("phone,method,status,used_at,expires_at")
        .eq("request_id", requestId).maybeSingle();
      if (lookupError || !saved || !isValidConsumeCandidate(saved, phone)) {
        return json(req, { error: "This verification does not match the phone number or has expired." }, 400);
      }

      let allowPendingMissedCall = false;
      if (saved.method === "missed_call") {
        let upstream: any;
        try {
          upstream = await api(`/status/${encodeURIComponent(requestId)}`, "GET");
        } catch (providerError) {
          await auditOtpEvent(db, phone, saved.method, "provider_failed", Number((providerError as any)?.status) || 502);
          throw providerError;
        }
        if (upstream.verified !== true || upstream.phone !== phone) {
          return json(req, { error: "Phone verification is not complete." }, 400);
        }
        allowPendingMissedCall = saved.status !== "verified";
      } else if (saved.method !== "voice" || saved.status !== "verified") {
        return json(req, { error: "Voice code has not been verified." }, 400);
      }

      const { data: consumed, error: consumeError } = await db.rpc("nacaller_consume_verification", {
        p_request_id: requestId,
        p_phone: phone,
        p_allow_pending_missed_call: allowPendingMissedCall,
      });
      if (consumeError) {
        await auditOtpEvent(db, phone, saved.method, "consume_failed", 503);
        console.error("NaCaller atomic consume RPC failed.");
        return json(req, { error: "Could not safely consume this verification. Please try again." }, 503);
      }
      if (consumed !== true) return json(req, { error: "This verification was already used, expired, or is not valid." }, 409);
      const auth = await issueVerifiedPhoneLoginLink(db, phone);
      return json(req, { verified: true, phone, consumed: true, auth });
    }
    return json(req, { error: "Unknown verification action." }, 400);
  } catch (error) {
    const status = Number((error as any)?.status) || 500;
    if (status === 402) console.error("NaCaller credits exhausted (402).");
    // Never log provider payloads, phone numbers, verification codes, or raw errors.
    console.error("NaCaller verification request failed.");
    const safeStatus = [400, 401, 402, 403, 404, 409, 410, 413, 429, 503].includes(status) ? status : 500;
    return json(req, { error: "Verification service temporarily unavailable. Please try again." }, safeStatus);
  }
});

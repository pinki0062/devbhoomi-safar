import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const BASE = "https://api.nacaller.com/api/verify";
function responseHeaders(req: Request): Headers {
  const headers = new Headers({
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Content-Type": "application/json",
    "Vary": "Origin",
  });
  const origin = req.headers.get("origin");
  if (origin) {
    const allowlist = (Deno.env.get("NACALLER_ALLOWED_ORIGINS") ?? "")
      .split(",").map((value) => value.trim()).filter(Boolean);
    if (allowlist.includes(origin)) headers.set("Access-Control-Allow-Origin", origin);
  }
  return headers;
}
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: responseHeaders(req) });

function normalizePhone(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const digits = value.replace(/\D/g, "");
  const ten = digits.slice(-10);
  return /^[6-9]\d{9}$/.test(ten) ? ten : null;
}
async function api(path: string, method: string, body?: unknown) {
  const key = Deno.env.get("NACALLER_API_KEY");
  if (!key) throw new Error("NaCaller is not configured on the server.");
  let response: Response;
  try {
    response = await fetch(BASE + path, {
      method,
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      ...(body ? { body: JSON.stringify(body) } : {}),
      signal: AbortSignal.timeout(8000),
    });
  } catch {
    throw Object.assign(new Error("NaCaller provider is temporarily unavailable."), { status: 503 });
  }

  if (!response.body) throw Object.assign(new Error("NaCaller returned an empty response."), { status: 502 });
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > 16_384) {
        await reader.cancel();
        throw Object.assign(new Error("NaCaller response exceeded the allowed size."), { status: 502 });
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const raw = new TextDecoder().decode(
    chunks.reduce((all, part) => {
      const merged = new Uint8Array(all.length + part.length);
      merged.set(all);
      merged.set(part, all.length);
      return merged;
    }, new Uint8Array()),
  );
  let data: any;
  try { data = JSON.parse(raw); } catch {
    throw Object.assign(new Error("NaCaller returned an invalid response."), { status: 502 });
  }
  if (!response.ok) {
    const status = [400, 401, 402, 404, 410, 429].includes(response.status) ? response.status : 502;
    throw Object.assign(new Error("NaCaller verification failed."), { status });
  }
  if (!data || typeof data !== "object" || Array.isArray(data)) {
    throw Object.assign(new Error("NaCaller returned an invalid response."), { status: 502 });
  }
  return data;
}
function getDb() {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) throw new Error("Verification storage is not configured.");
  return createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
}
Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const allowlist = (Deno.env.get("NACALLER_ALLOWED_ORIGINS") ?? "")
    .split(",").map((value) => value.trim()).filter(Boolean);
  // Browser-origin allowlisting is defense-in-depth, not caller authentication.
  // Native app requests normally have no Origin header and are handled without ACAO.
  if (origin && !allowlist.includes(origin)) {
    return new Response(JSON.stringify({ error: "Origin not allowed." }), {
      status: 403,
      headers: { "Content-Type": "application/json", "Vary": "Origin" },
    });
  }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: responseHeaders(req) });
  }
  try {
    const db = getDb();
    const url = new URL(req.url);
    const action = req.method === "GET"
      ? "status"
      : (await req.clone().json().catch(() => ({})))?.action;
    const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
    if (action === "start" || action === "voice") {
      const phone = normalizePhone(body.phone);
      if (!phone) return json(req, { error: "Enter a valid 10-digit Indian mobile number." }, 400);
      const { data: allowed, error: limitError } = await db.rpc("nacaller_allow_start", { p_phone: phone });
      if (limitError) throw new Error("Could not verify request limits. Please try again.");
      if (allowed !== true) return json(req, { error: "इस मोबाइल नंबर से 15 मिनट में अधिकतम 3 verification requests की अनुमति है। कृपया बाद में कोशिश करें।" }, 429);
      const isVoice = action === "voice";
      const data = await api("/start", "POST", {
        phone, reference: phone, ...(isVoice ? { method: "voice", language: body.language === "hi" || body.language === "te" ? body.language : "en" } : {}),
      });
      const requestId = isVoice ? data.id : data.requestId;
      if (typeof requestId !== "string" || !/^[A-Za-z0-9_-]{1,200}$/.test(requestId)) return json(req, { error: "NaCaller returned an invalid verification request." }, 502);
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
      const requestId = req.method === "GET" ? url.searchParams.get("requestId") : body.requestId;
      if (typeof requestId !== "string" || !/^[A-Za-z0-9_-]{1,200}$/.test(requestId)) {
        return json(req, { error: "A valid requestId is required." }, 400);
      }
      const { data: saved, error } = await db.from("nacaller_verifications").select("phone,method,expires_at,used_at").eq("request_id", requestId).maybeSingle();
      if (error || !saved || saved.used_at) return json(req, { error: "Verification request not found or already used." }, 404);
      if (new Date(saved.expires_at).getTime() <= Date.now()) {
        await db.from("nacaller_verifications").update({ status: "expired" }).eq("request_id", requestId).is("used_at", null);
        return json(req, { error: "Verification request has expired." }, 410);
      }
      const upstream = await api(`/status/${encodeURIComponent(requestId)}`, "GET");
      const verified = upstream.verified === true && upstream.phone === saved.phone;
      if (upstream.status === "expired") {
        await db.from("nacaller_verifications").update({ status: "expired" }).eq("request_id", requestId).is("used_at", null);
      }
      if (verified) await db.from("nacaller_verifications").update({ status: "verified" }).eq("request_id", requestId).is("used_at", null);
      return json(req, { status: verified ? "verified" : (upstream.status === "expired" ? "expired" : "pending"), verified });
    }
    if (action === "check") {
      const { id, code } = body;
      if (typeof id !== "string" || !/^[A-Za-z0-9_-]{1,200}$/.test(id) || typeof code !== "string" || !/^\d{6}$/.test(code)) return json(req, { error: "Enter the 6-digit code." }, 400);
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
          return json(req, {
            verified: false,
            error: (checkError as Error).message || "The code did not match.",
            attemptsLeft: Math.max(0, 5 - attempts)
          }, attempts >= 5 ? 429 : 400);
        }
        if (upstreamStatus === 410) {
          await db.from("nacaller_verifications").update({ status: "expired" })
            .eq("request_id", id).is("used_at", null);
          return json(req, { verified: false, error: "Verification code expired. Please request another call.", attemptsLeft: Math.max(0, 5 - attempts) }, 410);
        }
        throw checkError;
      }
      if (result.verified === true && result.phone === saved.phone) {
        await db.from("nacaller_verifications").update({ status: "verified" }).eq("request_id", id).is("used_at", null);
        return json(req, { verified: true, id, attemptsLeft: Math.max(0, 5 - attempts) });
      }
      return json(req, { verified: false, error: result.error ?? "The code did not match.", attemptsLeft: Math.max(0, 5 - attempts) }, attempts >= 5 ? 429 : 400);
    }
    if (action === "consume") {
      const phone = normalizePhone(body.phone);
      const requestId = body.requestId ?? body.id;
      if (!phone || typeof requestId !== "string" || !/^[A-Za-z0-9_-]{1,200}$/.test(requestId)) {
        return json(req, { error: "A valid phone and verification request are required." }, 400);
      }
      const { data: saved, error: lookupError } = await db.from("nacaller_verifications")
        .select("phone,method,status,used_at,expires_at")
        .eq("request_id", requestId).maybeSingle();
      if (lookupError || !saved || saved.phone !== phone || saved.used_at ||
          new Date(saved.expires_at).getTime() <= Date.now()) {
        return json(req, { error: "This verification does not match the phone number or has expired." }, 400);
      }

      let allowPendingMissedCall = false;
      if (saved.method === "missed_call") {
        const upstream = await api(`/status/${encodeURIComponent(requestId)}`, "GET");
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
        console.error("NaCaller atomic consume RPC failed.");
        return json(req, { error: "Could not safely consume this verification. Please try again." }, 503);
      }
      if (consumed !== true) return json(req, { error: "This verification was already used, expired, or is not valid." }, 409);
      return json(req, { verified: true, phone, consumed: true });
    }
    return json(req, { error: "Unknown verification action." }, 400);
  } catch (error) {
    const status = Number((error as any)?.status) || 500;
    if (status === 402) console.error("NaCaller credits exhausted (402).");
    // Never log provider payloads, phone numbers, verification codes, or raw errors.
    console.error("NaCaller verification request failed.");
    const safeStatus = [400, 401, 402, 404, 410, 429, 503].includes(status) ? status : 500;
    return json(req, { error: "Verification service temporarily unavailable. Please try again." }, safeStatus);
  }
});

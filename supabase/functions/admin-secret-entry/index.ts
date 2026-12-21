import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function safeEqual(a: string, b: string): boolean {
  const encoder = new TextEncoder();
  const aa = encoder.encode(a);
  const bb = encoder.encode(b);
  let diff = aa.length ^ bb.length;
  const length = Math.max(aa.length, bb.length);
  for (let i = 0; i < length; i++) diff |= (aa[i] ?? 0) ^ (bb[i] ?? 0);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
    status, headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
  if (req.method !== "POST") return json({ authorized: false }, 405);

  try {
    const authHeader = req.headers.get("Authorization") || "";
    if (!authHeader.startsWith("Bearer ")) return json({ authorized: false }, 401);
    const token = authHeader.slice(7);
    const secret = Deno.env.get("ADMIN_ENTRY_CODE");
    const url = Deno.env.get("SUPABASE_URL");
    const key = Deno.env.get("SUPABASE_ANON_KEY") ||
      (Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ? JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS")!).default : "");
    if (!secret || !url || !key) return json({ authorized: false, error: "Admin entry is not configured." }, 503);

    const supabase = createClient(url, key, {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await supabase.auth.getUser(token);
    if (userError || !userData.user) return json({ authorized: false, reason: "auth_user_invalid" }, 401);

    const body = await req.json().catch(() => ({}));
    const submitted = typeof body?.code === "string" ? body.code : "";
    if (!submitted || submitted.length > 32 || !safeEqual(submitted, secret)) return json({ authorized: false, reason: "secret_code_invalid" }, 403);

    const { data: access, error: accessError } = await supabase.rpc("get_my_admin_access");
    if (accessError) return json({ authorized: false, reason: "admin_access_rpc_error", error_code: accessError.code || null }, 500);
    if (!access || access.active !== true || !["owner", "operator"].includes(access.admin_level)) {
      return json({ authorized: false, reason: "admin_access_not_granted" }, 403);
    }
    return json({ authorized: true, admin_level: access.admin_level });
  } catch (_error) {
    // Do not expose exception text, credentials, tokens, or submitted secret.
    return json({ authorized: false, reason: "request_processing_error" }, 400);
  }
});

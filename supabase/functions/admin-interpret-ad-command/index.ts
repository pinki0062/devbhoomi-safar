import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...corsHeaders, "Content-Type": "application/json" },
});

type Intent = { action?: string; target_query?: string; ad_brief?: string; start_date?: string | null; end_date?: string | null; placement?: string; advertiser_type?: string };

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const authorization = req.headers.get("Authorization") || "";
    if (!authorization.startsWith("Bearer ")) return json({ error: "Login required" }, 401);
    const url = Deno.env.get("SUPABASE_URL") || "";
    const anon = Deno.env.get("SUPABASE_ANON_KEY") || "";
    if (!url || !anon) return json({ error: "Supabase Edge Function configuration missing" }, 503);
    const client = createClient(url, anon, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false } });
    const { data: userData, error: userError } = await client.auth.getUser();
    if (userError || !userData.user) return json({ error: "Invalid session" }, 401);
    const { data: access, error: accessError } = await client.rpc("get_my_admin_access");
    if (accessError || access?.active !== true || !["owner", "operator"].includes(access?.admin_level)) return json({ error: "Admin permission required" }, 403);
    const apiKey = Deno.env.get("OPENAI_API_KEY");
    if (!apiKey) return json({ error: "OPENAI_API_KEY Supabase Edge Function Secret में सेट नहीं है।" }, 503);
    const body = await req.json().catch(() => ({}));
    const command = typeof body.command === "string" ? body.command.trim() : "";
    if (!command || command.length > 1500) return json({ error: "कमांड 1 से 1500 अक्षरों में लिखें।" }, 400);
    const response = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST", headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: "gpt-4.1-mini", temperature: 0,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: `You are an intent parser for Devbhoomi Safar advertisement administration. Understand Hindi and English commands. Return JSON only with keys: action (one of create,pause,activate,delete,report,unknown), target_query (string), ad_brief (string), start_date (YYYY-MM-DD or null), end_date (YYYY-MM-DD or null), placement (one of poster,devbhoomi_ticker,partner_ticker), advertiser_type (one of platform,hotel,taxi). Create means draft a new advertisement. Choose placement from explicit user intent: own Devbhoomi Safar offers default to devbhoomi_ticker; hotel/taxi/partner promotions default to partner_ticker; choose poster only when user explicitly asks for a poster/banner/image. advertiser_type must match platform, hotel, or taxi. Activate means approve and publish an existing ad only when the user clearly asks to run/publish/activate it. Pause and delete must identify an existing ad using target_query. Delete is only a request; the app will always ask for human confirmation. Never infer or invent a date. Extract only explicit calendar dates; if a relative date is used, set dates null and explain it in ad_brief only if needed. For create, ad_brief should preserve all user-provided factual details and offers without inventing claims. If intent is ambiguous, use unknown. Do not execute actions.` },
          { role: "user", content: command },
        ],
      }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) return json({ error: result?.error?.message || "AI provider request failed" }, 502);
    let parsed: Intent;
    try { parsed = JSON.parse(result?.choices?.[0]?.message?.content || "{}"); } catch { return json({ error: "AI intent response format invalid" }, 502); }
    const allowed = ["create", "pause", "activate", "delete", "report", "unknown"];
    const action = allowed.includes(String(parsed.action)) ? String(parsed.action) : "unknown";
    const datePattern = /^20\d{2}-\d{2}-\d{2}$/;
    const start_date = typeof parsed.start_date === "string" && datePattern.test(parsed.start_date) ? parsed.start_date : null;
    const end_date = typeof parsed.end_date === "string" && datePattern.test(parsed.end_date) ? parsed.end_date : null;
    const placement = ["poster", "devbhoomi_ticker", "partner_ticker"].includes(String(parsed.placement)) ? String(parsed.placement) : "devbhoomi_ticker";\n    const advertiser_type = ["platform", "hotel", "taxi"].includes(String(parsed.advertiser_type)) ? String(parsed.advertiser_type) : "platform";\n    return json({ action, target_query: String(parsed.target_query || "").trim().slice(0, 160), ad_brief: String(parsed.ad_brief || "").trim().slice(0, 1200), start_date, end_date, placement, advertiser_type });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unexpected error" }, 500);
  }
});

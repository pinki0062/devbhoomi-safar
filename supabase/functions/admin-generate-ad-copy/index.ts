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

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const auth = req.headers.get("Authorization") || "";
    if (!auth.startsWith("Bearer ")) return json({ error: "Login required" }, 401);
    const url = Deno.env.get("SUPABASE_URL") || "";
    const anon = Deno.env.get("SUPABASE_ANON_KEY") || "";
    if (!url || !anon) return json({ error: "Supabase Edge Function configuration missing: SUPABASE_URL / SUPABASE_ANON_KEY" }, 503);
    const client = createClient(url, anon, { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
    const { data: userData, error: userError } = await client.auth.getUser();
    if (userError || !userData.user) return json({ error: "Invalid session" }, 401);
    const { data: access, error: accessError } = await client.rpc("get_my_admin_access");
    if (accessError || access?.active !== true || !["owner", "operator"].includes(access?.admin_level)) {
      return json({ error: "Admin permission required" }, 403);
    }
    const apiKey = Deno.env.get("OPENAI_API_KEY");
    if (!apiKey) return json({ error: "OPENAI_API_KEY Supabase Edge Function Secret में सेट नहीं है।" }, 503);
    const body = await req.json().catch(() => ({}));
    const prompt = typeof body.prompt === "string" ? body.prompt.trim() : "";
    const language = body.language === "English" ? "English" : "Hindi";
    if (!prompt || prompt.length > 1500) return json({ error: "विज्ञापन विवरण 1 से 1500 अक्षरों में लिखें।" }, 400);
    const response = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: "gpt-4.1-mini",
        temperature: 0.7,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: `You write truthful, attractive short advertisements for Devbhoomi Safar, an Uttarakhand travel marketplace. Return only JSON with title and message. Write in ${language}. Do not invent prices, discounts, phone numbers, guarantees, or facts not present in the user's brief. Keep title under 70 characters and message under 240 characters.` },
          { role: "user", content: prompt },
        ],
      }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) return json({ error: result?.error?.message || "AI provider request failed" }, 502);
    const content = result?.choices?.[0]?.message?.content;
    let parsed: { title?: string; message?: string };
    try { parsed = JSON.parse(content || "{}"); } catch { return json({ error: "AI response format invalid" }, 502); }
    const title = String(parsed.title || "").trim().slice(0, 70);
    const message = String(parsed.message || "").trim().slice(0, 240);
    if (!title || !message) return json({ error: "AI did not return complete ad copy" }, 502);
    return json({ title, message });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unexpected error" }, 500);
  }
});

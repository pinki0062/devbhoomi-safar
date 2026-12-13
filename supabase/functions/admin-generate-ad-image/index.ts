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
    const authorization = req.headers.get("Authorization") || "";
    if (!authorization.startsWith("Bearer ")) return json({ error: "Login required" }, 401);
    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
    if (!supabaseUrl || !anonKey) return json({ error: "Supabase Edge Function configuration missing: SUPABASE_URL / SUPABASE_ANON_KEY" }, 503);
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } }, auth: { persistSession: false },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData.user) return json({ error: "Invalid session" }, 401);
    const { data: access, error: accessError } = await userClient.rpc("get_my_admin_access");
    if (accessError || access?.active !== true || !["owner", "operator"].includes(access?.admin_level)) {
      return json({ error: "Admin permission required" }, 403);
    }
    const apiKey = Deno.env.get("OPENAI_API_KEY");
    if (!apiKey) return json({ error: "OPENAI_API_KEY Supabase Edge Function Secret में सेट नहीं है।" }, 503);
    const body = await req.json().catch(() => ({}));
    const prompt = typeof body.prompt === "string" ? body.prompt.trim() : "";
    const title = typeof body.title === "string" ? body.title.trim().slice(0, 70) : "";
    const language = body.language === "English" ? "English" : "Hindi";
    if (!prompt || prompt.length > 1200) return json({ error: "विज्ञापन विवरण 1 से 1200 अक्षरों में लिखें।" }, 400);
    const imagePrompt = `Create a polished, premium promotional banner image for Devbhoomi Safar, an Uttarakhand travel and tourism marketplace. Subject: ${title}. Brief: ${prompt}. Language context: ${language}. Wide landscape composition with a clean central subject, attractive professional travel-ad aesthetic, natural realistic photography, vivid but tasteful colors, generous uncluttered negative space for text overlay. Do not include any text, letters, logos, watermarks, prices, phone numbers, or fabricated claims in the image.`;
    const response = await fetch("https://api.openai.com/v1/images/generations", {
      method: "POST",
      headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({ model: "gpt-image-1", prompt: imagePrompt, size: "1536x1024", quality: "medium", output_format: "png" }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) return json({ error: result?.error?.message || "AI image provider request failed" }, 502);
    const imageBase64 = result?.data?.[0]?.b64_json;
    if (typeof imageBase64 !== "string" || !imageBase64) return json({ error: "AI provider ने image data नहीं लौटाया।" }, 502);
    return json({ image_base64: imageBase64, mime_type: "image/png" });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unexpected error" }, 500);
  }
});

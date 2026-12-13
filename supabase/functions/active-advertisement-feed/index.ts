import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Content-Type": "application/json",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "GET") return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers: cors });
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return new Response(JSON.stringify({ error: "Server configuration missing" }), { status: 500, headers: cors });

  const supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const now = new Date().toISOString();
  const { data: ads, error: adsError } = await supabase
    .from("ads").select("id,title,message,advertiser_type,image_path,start_at,end_at")
    .eq("active", true).eq("approval_status", "approved")
    .or(`start_at.is.null,start_at.lte.${now}`).or(`end_at.is.null,end_at.gt.${now}`)
    .order("created_at", { ascending: false }).limit(20);
  if (adsError) return new Response(JSON.stringify({ error: adsError.message }), { status: 500, headers: cors });

  const feed = await Promise.all((ads || []).map(async (ad) => {
    const { data: mediaRows, error: mediaError } = await supabase
      .from("advertisement_media")
      .select("id,storage_path,media_type,mime_type,file_name,size_bytes,sort_order")
      .eq("ad_id", ad.id).order("sort_order", { ascending: true }).order("created_at", { ascending: true });
    const media = [];
    if (!mediaError && mediaRows) {
      for (const item of mediaRows) {
        const { data: signed, error } = await supabase.storage.from("advertisement-images").createSignedUrl(item.storage_path, 3600);
        media.push({ ...item, media_url: error ? null : signed?.signedUrl || null });
      }
    }
    let image_url = null;
    if (ad.image_path) {
      const { data: signed, error } = await supabase.storage.from("advertisement-images").createSignedUrl(ad.image_path, 3600);
      image_url = error ? null : signed?.signedUrl || null;
    }
    return { ...ad, image_url, media };
  }));
  return new Response(JSON.stringify({ advertisements: feed, generated_at: now }), { status: 200, headers: cors });
});

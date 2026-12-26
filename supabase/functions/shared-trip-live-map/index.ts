import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });

function bytesToHex(bytes: Uint8Array) {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}
async function hashToken(token: string) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  return bytesToHex(new Uint8Array(digest));
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const endpoint = url + "/functions/v1/shared-trip-live-map";

  if (req.method === "GET") {
    const html = `<!doctype html><html lang="hi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Devbhoomi Safar · Live Trip Map</title><link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css"><style>body{margin:0;font:16px system-ui;color:#123047;background:#f5f9fc}header{padding:16px;background:#149bd7;color:white;font-weight:700}main{padding:16px}#map{height:68vh;min-height:320px;border-radius:14px;overflow:hidden;background:#e5edf3}.muted{color:#526b7d;font-size:14px;margin:12px 0}</style></head><body><header>Devbhoomi Safar · Sharing Taxi Live Map</header><main><div id="status" class="muted">सुरक्षित Live Location प्राप्त हो रही है…</div><div id="map"></div><div class="muted">यह लिंक सीमित समय के लिए है। यात्रा समाप्त या लिंक बंद होने पर Location उपलब्ध नहीं रहेगी।</div></main><script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script><script>
const token=location.hash.slice(1).replace(/^token=/,'');history.replaceState(null,'',location.pathname);
const statusEl=document.getElementById('status');let map=null,marker=null,timer=null,dead=false;
async function refresh(){if(dead)return;try{const r=await fetch('${endpoint}',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'location',token})});const d=await r.json();if(!r.ok||!d.location){dead=true;clearInterval(timer);statusEl.textContent=d.error||'यह Live Map लिंक समाप्त या बंद हो चुका है।';return;}const p=d.location;const lat=Number(p.latitude),lng=Number(p.longitude);if(!Number.isFinite(lat)||!Number.isFinite(lng))throw new Error('Location data invalid');if(!map){map=L.map('map').setView([lat,lng],15);L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'© OpenStreetMap'}).addTo(map);marker=L.marker([lat,lng]).addTo(map);}else{marker.setLatLng([lat,lng]);map.panTo([lat,lng]);}statusEl.textContent=(p.is_stale?'⚠ Location update पुराना है · ':'● Live Location · ')+new Date(p.updated_at).toLocaleTimeString();}catch(e){statusEl.textContent='Live Location अभी उपलब्ध नहीं है। पुनः प्रयास जारी है…';}}
if(!/^[0-9a-f]{64}$/.test(token)){statusEl.textContent='गलत या अधूरा Live Map लिंक।';}else{refresh();timer=setInterval(refresh,10000);}
</script></body></html>`;
    return new Response(html, { headers: { ...cors, "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" } });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  let body: any;
  try { body = await req.json(); } catch { return json({ error: "Invalid request" }, 400); }

  if (body?.action === "location") {
    const token = String(body.token || "");
    if (!/^[0-9a-f]{64}$/.test(token)) return json({ error: "Invalid link" }, 400);
    const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
    const tokenHash = await hashToken(token);
    const now = new Date().toISOString();
    const { data: share, error: shareError } = await admin.from("shared_taxi_public_location_shares")
      .select("trip_id").eq("token_hash", tokenHash).is("revoked_at", null).gt("expires_at", now).maybeSingle();
    if (shareError || !share) return json({ error: "यह Live Map लिंक समाप्त या बंद हो चुका है।" }, 404);
    const { data: trip } = await admin.from("shared_taxi_trips").select("id")
      .eq("id", share.trip_id).in("status", ["scheduled", "started"]).maybeSingle();
    if (!trip) return json({ error: "यह यात्रा पूरी या रद्द हो चुकी है।" }, 404);
    const { data: passenger } = await admin.from("shared_taxi_bookings").select("id")
      .eq("trip_id", trip.id).eq("status", "confirmed").limit(1).maybeSingle();
    if (!passenger) return json({ error: "इस यात्रा की पुष्टि की गई बुकिंग उपलब्ध नहीं है।" }, 404);
    const { data: location, error: locationError } = await admin.from("shared_taxi_driver_locations")
      .select("latitude,longitude,accuracy_meters,updated_at,expires_at")
      .eq("trip_id", trip.id).gt("expires_at", now).maybeSingle();
    if (locationError || !location) return json({ error: "Driver की Live Location अभी उपलब्ध नहीं है।" }, 404);
    return json({ location: {
      latitude: location.latitude, longitude: location.longitude,
      accuracy_meters: location.accuracy_meters, updated_at: location.updated_at,
      is_stale: Date.now() - new Date(location.updated_at).getTime() > 45000
    } });
  }

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return json({ error: "Login required" }, 401);
  const userClient = createClient(url, anonKey, { auth: { persistSession: false }, global: { headers: { Authorization: authHeader } } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "Login required" }, 401);

  if (body?.action === "create") {
    const tripId = String(body.trip_id || "");
    if (!/^[0-9a-f-]{36}$/i.test(tripId)) return json({ error: "Invalid trip" }, 400);
    const token = bytesToHex(crypto.getRandomValues(new Uint8Array(32)));
    const { data, error } = await userClient.rpc("customer_create_shared_trip_public_share", {
      p_trip_id: tripId, p_token_hash: await hashToken(token),
    });
    if (error) return json({ error: error.message || "Link create failed" }, 403);
    return json({ link: endpoint + "#" + token, expires_at: data });
  }

  if (body?.action === "revoke") {
    const tripId = String(body.trip_id || "");
    const { data, error } = await userClient.rpc("customer_revoke_shared_trip_public_share", { p_trip_id: tripId });
    if (error) return json({ error: error.message || "Link revoke failed" }, 403);
    return json({ revoked: data === true });
  }
  return json({ error: "Unknown action" }, 400);
});

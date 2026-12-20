import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
}
function validPoint(lat: unknown, lng: unknown) {
  return lat !== null && lat !== undefined && lng !== null && lng !== undefined
    && String(lat).trim() !== "" && String(lng).trim() !== ""
    && Number.isFinite(Number(lat)) && Number.isFinite(Number(lng))
    && Number(lat) >= -90 && Number(lat) <= 90 && Number(lng) >= -180 && Number(lng) <= 180;
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);
  try {
    const authorization = req.headers.get("Authorization") || "";
    const userToken = authorization.startsWith("Bearer ") ? authorization.slice(7).trim() : "";
    const requestApiKey = req.headers.get("apikey") || Deno.env.get("SUPABASE_ANON_KEY") || "";
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const googleKey = Deno.env.get("GOOGLE_MAPS_API_KEY");
    if (!userToken || !requestApiKey || !supabaseUrl) return json({ error: "Signed-in driver session required" }, 401);
    if (!serviceRoleKey || !googleKey) return json({ error: "Server geocoding credentials are not configured" }, 503);

    const userClient = createClient(supabaseUrl, requestApiKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${userToken}` } },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser(userToken);
    if (userError || !userData?.user?.id) return json({ error: "A valid signed-in session is required" }, 401);

    const body = await req.json();
    if (!validPoint(body?.latitude, body?.longitude)) return json({ error: "Valid driver GPS coordinates required" }, 400);
    const adminClient = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: driver, error: driverError } = await adminClient
      .from("driver_profiles").select("verification_status,online")
      .eq("user_id", userData.user.id).maybeSingle();
    if (driverError || driver?.verification_status !== "approved" || driver?.online !== true) {
      return json({ error: "केवल Approved और Online Driver की GPS district जाँची जा सकती है।" }, 403);
    }

    const url = new URL("https://maps.googleapis.com/maps/api/geocode/json");
    url.searchParams.set("latlng", `${Number(body.latitude)},${Number(body.longitude)}`);
    url.searchParams.set("key", googleKey);
    url.searchParams.set("region", "in");
    const response = await fetch(url);
    const geocode = await response.json().catch(() => ({}));
    if (!response.ok || geocode.status !== "OK" || !Array.isArray(geocode.results)) {
      return json({ error: "Google Reverse Geocoding से Driver का जिला सत्यापित नहीं हुआ।", provider_status: geocode.status || response.status }, 502);
    }
    const matchedResult = geocode.results.find((item: any) => {
      const parts = Array.isArray(item.address_components) ? item.address_components : [];
      return parts.some((part: any) => Array.isArray(part.types) && part.types.includes("administrative_area_level_2"))
        && parts.some((part: any) => Array.isArray(part.types) && part.types.includes("administrative_area_level_1"))
        && parts.some((part: any) => Array.isArray(part.types) && part.types.includes("country"));
    });
    const components = Array.isArray(matchedResult?.address_components) ? matchedResult.address_components : [];
    const districtComponent = components.find((item: any) => Array.isArray(item.types) && item.types.includes("administrative_area_level_2"));
    const stateComponent = components.find((item: any) => Array.isArray(item.types) && item.types.includes("administrative_area_level_1"));
    const countryComponent = components.find((item: any) => Array.isArray(item.types) && item.types.includes("country"));
    if (!districtComponent?.long_name || !/uttarakhand/i.test(String(stateComponent?.long_name || "")) || countryComponent?.short_name !== "IN") {
      return json({ error: "Driver GPS लोकेशन उत्तराखंड के किसी सत्यापित जिले में नहीं मिली।" }, 422);
    }

    const { data: activeAreas, error: areasError } = await adminClient
      .from("service_areas").select("district").eq("active", true);
    if (areasError) return json({ error: "Active Uttarakhand districts could not be verified" }, 503);
    const district = (activeAreas || []).map((row: any) => String(row.district || "").trim())
      .find((name: string) => name && name.toLocaleLowerCase("en-IN") === String(districtComponent.long_name).trim().toLocaleLowerCase("en-IN"));
    if (!district) return json({ error: "Google का जिला Active Service Areas में उपलब्ध नहीं है।", detected_district: districtComponent.long_name }, 422);
    return json({ district, provider: "google_reverse_geocoding", verified: true });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unexpected district lookup error" }, 500);
  }
});

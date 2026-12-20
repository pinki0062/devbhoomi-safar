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
  if (lat === null || lat === undefined || lng === null || lng === undefined) return false;
  if (String(lat).trim() === "" || String(lng).trim() === "") return false;
  return Number.isFinite(Number(lat)) && Number.isFinite(Number(lng))
    && Number(lat) >= -90 && Number(lat) <= 90 && Number(lng) >= -180 && Number(lng) <= 180;
}
function waypoint(address: string, lat: unknown, lng: unknown, placeId?: string) {
  if (validPoint(lat, lng)) return { location: { latLng: { latitude: Number(lat), longitude: Number(lng) } } };
  if (placeId && !String(placeId).startsWith('ors:')) return { placeId: String(placeId) };
  return { address };
}
async function googleFetch(url: string, apiKey: string, body?: unknown, fieldMask?: string) {
  const response = await fetch(url, {
    method: body === undefined ? "GET" : "POST",
    headers: { "X-Goog-Api-Key": apiKey, ...(fieldMask ? { "X-Goog-FieldMask": fieldMask } : {}), ...(body === undefined ? {} : { "Content-Type": "application/json" }) },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data?.error?.message || `Google Maps API failed (${response.status})`);
  return data;
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);
  const apiKey = Deno.env.get("GOOGLE_MAPS_API_KEY");
  const orsKey = Deno.env.get("ORS_API_KEY");
  try {
    const body = await req.json();
    // Require a real authenticated user for every billable Maps/Places operation.
    // Function JWT verification alone also accepts the project's public anon JWT.
    const authorization = req.headers.get("Authorization") || "";
    const userToken = authorization.startsWith("Bearer ") ? authorization.slice("Bearer ".length).trim() : "";
    const requestApiKey = req.headers.get("apikey") || Deno.env.get("SUPABASE_ANON_KEY") || "";
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    if (!userToken || !requestApiKey || !supabaseUrl) {
      return json({ error: "A signed-in user session is required for Maps and Places." }, 401);
    }
    const userClient = createClient(supabaseUrl, requestApiKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${userToken}` } },
    });
    const { data: userData, error: userError } = await userClient.auth.getUser(userToken);
    if (userError || !userData?.user?.id) {
      return json({ error: "A valid signed-in user session is required." }, 401);
    }
    const action = String(body?.action || "");
    if (action === "reverse_geocode_driver") {
      if (!apiKey) return json({ error: "Google Maps Geocoding API key उपलब्ध नहीं है।" }, 503);
      if (!validPoint(body.latitude, body.longitude)) return json({ error: "Valid driver GPS coordinates required" }, 400);
      const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
      if (!serviceRoleKey) return json({ error: "Server verification credentials are not configured" }, 503);
      const adminClient = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
      const { data: driver, error: driverError } = await adminClient
        .from("driver_profiles").select("verification_status,online")
        .eq("user_id", userData.user.id).maybeSingle();
      if (driverError || driver?.verification_status !== "approved" || driver?.online !== true) {
        return json({ error: "केवल Approved और Online Driver की GPS district जाँची जा सकती है।" }, 403);
      }
      const geocodeUrl = new URL("https://maps.googleapis.com/maps/api/geocode/json");
      geocodeUrl.searchParams.set("latlng", String(Number(body.latitude)) + "," + String(Number(body.longitude)));
      geocodeUrl.searchParams.set("key", apiKey);
      geocodeUrl.searchParams.set("region", "in");
      const response = await fetch(geocodeUrl);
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
      if (areasError) return json({ error: "Active Uttarakhand districts could not be verified." }, 503);
      const district = (activeAreas || []).map((row: any) => String(row.district || "").trim())
        .find((name: string) => name && name.toLocaleLowerCase("en-IN") === String(districtComponent.long_name).trim().toLocaleLowerCase("en-IN"));
      if (!district) return json({ error: "Google ने जो जिला लौटाया वह Active Service Areas में उपलब्ध नहीं है।", detected_district: districtComponent.long_name }, 422);
      return json({ district, provider: "google_reverse_geocoding", verified: true });
    }
    if (action === "autocomplete") {
      if (!apiKey) return json({ suggestions: [], provider: "openrouteservice", message: "Google Places is unavailable; enter the full address." });
      const input = String(body.input || "").trim();
      if (input.length < 3 || input.length > 200) return json({ suggestions: [] });
      const data = await googleFetch("https://places.googleapis.com/v1/places:autocomplete", apiKey, {
        input, languageCode: body.language === "en" ? "en" : "hi", includedRegionCodes: ["in"]
      }, "suggestions.placePrediction.placeId,suggestions.placePrediction.text,suggestions.placePrediction.structuredFormat");
      const suggestions = (data.suggestions || []).map((item: any) => {
        const p = item.placePrediction || {};
        return { placeId: p.placeId, description: p.text?.text || "", mainText: p.structuredFormat?.mainText?.text || p.text?.text || "", secondaryText: p.structuredFormat?.secondaryText?.text || "" };
      }).filter((item: any) => item.placeId && item.description);
      return json({ suggestions });
    }
    if (action === "details") {
      if (!apiKey) return json({ error: "Google Places Details के लिए Google Maps key उपलब्ध नहीं है। पूरा पता manually भरें।" }, 503);
      const placeId = String(body.place_id || "").trim();
      if (!placeId || placeId.length > 300 || placeId.startsWith("ors:")) return json({ error: "Valid Google Place ID required" }, 400);
      const data = await googleFetch(`https://places.googleapis.com/v1/places/${encodeURIComponent(placeId)}`, apiKey, undefined, "id,displayName,formattedAddress,location");
      return json({ place_id: data.id || placeId, name: data.displayName?.text || "", address: data.formattedAddress || "", latitude: data.location?.latitude ?? null, longitude: data.location?.longitude ?? null });
    }
    if (action !== "route" && action !== "create_taxi_booking") return json({ error: "Unsupported action" }, 400);
    const pickup = String(body.pickup || "").trim();
    const drop = String(body.drop || "").trim();
    if (!pickup || !drop || pickup.length > 300 || drop.length > 300) return json({ error: "Valid pickup and drop are required" }, 400);
    const stops = Array.isArray(body.stops) ? body.stops : [];
    if (stops.length > 2) return json({ error: "अधिकतम 2 बीच के Stops जोड़ सकते हैं।" }, 400);
    const cleanStops = stops.map((s: any) => ({ address: String(s?.address || "").trim(), place_id: String(s?.place_id || "").trim(), latitude: s?.latitude ?? null, longitude: s?.longitude ?? null }));
    if (cleanStops.some((s: any) => !s.address || s.address.length > 300 || ((s.latitude === null) !== (s.longitude === null)) || (s.latitude !== null && !validPoint(s.latitude, s.longitude)))) return json({ error: "किसी Stop की लोकेशन सही नहीं है।" }, 400);
    if (action === "create_taxi_booking" && String(body.booking_type || "") !== "outstation_personal" && cleanStops.length) return json({ error: "बीच के Stops केवल Outstation Personal में जोड़ें।" }, 400);
    let route: any = null;
    let routeGeometry: any = null;
    let meters = 0;
    let seconds = 0;
    let provider = "";
    let originPoint: any = null;
    let destinationPoint: any = null;
    let resolvedStops: any[] = [];

    // Prefer Google Routes when a key is configured. Any Google failure falls back to ORS.
    if (apiKey) {
      try {
        const origin = waypoint(pickup, body.pickup_latitude, body.pickup_longitude, body.pickup_place_id);
        const destination = waypoint(drop, body.drop_latitude, body.drop_longitude, body.drop_place_id);
        const intermediates = cleanStops.map((s: any) => waypoint(s.address, s.latitude, s.longitude, s.place_id));
        const routeData = await googleFetch("https://routes.googleapis.com/directions/v2:computeRoutes", apiKey, {
          origin, destination, intermediates, travelMode: "DRIVE", routingPreference: "TRAFFIC_AWARE",
          computeAlternativeRoutes: false, languageCode: body.language === "en" ? "en" : "hi", units: "METRIC"
        }, "routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline,routes.legs.startLocation.latLng,routes.legs.endLocation.latLng");
        route = routeData.routes?.[0];
        routeGeometry = route?.polyline?.encodedPolyline ? { type: "encoded_polyline", value: route.polyline.encodedPolyline } : null;
        meters = Number(route?.distanceMeters);
        seconds = Number(String(route?.duration || "0s").replace(/s$/, ""));
        if (!Number.isFinite(meters) || meters <= 0 || !Number.isFinite(seconds)) throw new Error("Google Routes returned no valid route");
        const legs = Array.isArray(route.legs) ? route.legs : [];
        const first = legs[0]?.startLocation?.latLng || {};
        const last = legs[legs.length - 1]?.endLocation?.latLng || {};
        originPoint = validPoint(body.pickup_latitude, body.pickup_longitude)
          ? { latitude: Number(body.pickup_latitude), longitude: Number(body.pickup_longitude) }
          : { latitude: first.latitude ?? null, longitude: first.longitude ?? null };
        destinationPoint = validPoint(body.drop_latitude, body.drop_longitude)
          ? { latitude: Number(body.drop_latitude), longitude: Number(body.drop_longitude) }
          : { latitude: last.latitude ?? null, longitude: last.longitude ?? null };
        resolvedStops = cleanStops.map((s: any, i: number) => { const p = legs[i]?.endLocation?.latLng || {}; return { ...s, latitude: s.latitude ?? p.latitude ?? null, longitude: s.longitude ?? p.longitude ?? null }; });
        provider = "google_maps";
      } catch (_googleError) {
        provider = "";
      }
    }

    if (!provider) {
      if (!orsKey) return json({ error: "Google Routes उपलब्ध नहीं है और ORS_API_KEY भी Supabase secrets में सेट नहीं है।" }, 503);
      async function resolvePoint(address: string, lat: unknown, lng: unknown) {
        if (validPoint(lat, lng)) return { latitude: Number(lat), longitude: Number(lng) };
        const url = new URL("https://api.openrouteservice.org/geocode/search");
        url.searchParams.set("text", address); url.searchParams.set("boundary.country", "IND"); url.searchParams.set("size", "1");
        const response = await fetch(url, { headers: { Authorization: orsKey } });
        const data = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(data?.error?.message || data?.error?.code || "OpenRouteService geocoding failed");
        const coords = data?.features?.[0]?.geometry?.coordinates;
        if (!Array.isArray(coords) || coords.length < 2) throw new Error(`इस पते की सही map location नहीं मिली: ${address}. पूरा पता लिखें या GPS location चुनें।`);
        return { longitude: Number(coords[0]), latitude: Number(coords[1]) };
      }
      originPoint = await resolvePoint(pickup, body.pickup_latitude, body.pickup_longitude);
      destinationPoint = await resolvePoint(drop, body.drop_latitude, body.drop_longitude);
      resolvedStops = [];
      for (const s of cleanStops) resolvedStops.push({ ...s, ...await resolvePoint(s.address, s.latitude, s.longitude) });
      const coordinates = [originPoint, ...resolvedStops, destinationPoint].map((p: any) => [p.longitude, p.latitude]);
      const response = await fetch("https://api.openrouteservice.org/v2/directions/driving-car/geojson", {
        method: "POST", headers: { Authorization: orsKey, "Content-Type": "application/json", Accept: "application/geo+json, application/json" },
        body: JSON.stringify({ coordinates, instructions: false, preference: "recommended", units: "m" })
      });
      const data = await response.json().catch(() => ({}));
      if (!response.ok) return json({ error: data?.error?.message || data?.error?.code || "OpenRouteService route request failed" }, response.status);
      const summary = data?.features?.[0]?.properties?.summary;
      const orsCoordinates = data?.features?.[0]?.geometry?.coordinates;
      routeGeometry = Array.isArray(orsCoordinates) ? { type: "geojson_coordinates", value: orsCoordinates } : null;
      meters = Number(summary?.distance); seconds = Number(summary?.duration);
      if (!Number.isFinite(meters) || meters <= 0 || !Number.isFinite(seconds)) return json({ error: "OpenRouteService से valid route नहीं मिला। Pickup, Drop और Stops जाँचें।" }, 404);
      provider = "openrouteservice";
    }

    const distanceKm = Number((meters / 1000).toFixed(2));
    const durationText = `${Math.round(seconds / 60)} min`;
    if (action === "route") {
      const pickupArea = body.resolve_pickup_area === true
        ? await resolvePickupArea(originPoint, apiKey, orsKey)
        : null;
      return json({ distanceKm, distanceText: `${(meters / 1000).toFixed(1)} km`, durationText, provider, routeGeometry, originPoint, destinationPoint, stops: resolvedStops, ...(pickupArea ? { pickupArea } : {}) });
    }

    const bookingType = String(body.booking_type || "");
    const vehicleCategory = String(body.vehicle_category || "").trim();
    const scheduledAt = String(body.scheduled_at || "");
    const scheduledMs = Date.parse(scheduledAt);
    if (!["local", "outstation_personal"].includes(bookingType) || !vehicleCategory || vehicleCategory.length > 40 || !Number.isFinite(scheduledMs) || scheduledMs < Date.now() - 5 * 60 * 1000 || distanceKm > 2000) return json({ error: "Invalid taxi booking details or route distance" }, 400);
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!serviceRoleKey) return json({ error: "Server booking credentials are not configured" }, 503);
    const adminClient = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: bookingId, error: bookingError } = await adminClient.rpc("create_taxi_booking_with_quote_server_multistop", {
      p_customer_id: userData.user.id, p_booking_type: bookingType, p_vehicle_category: vehicleCategory,
      p_pickup: pickup, p_drop_location: drop, p_scheduled_at: new Date(scheduledMs).toISOString(),
      p_distance_km: distanceKm, p_distance_source: provider === "google_maps" ? "google_maps_server_verified" : "openrouteservice_server_verified",
      p_pickup_latitude: originPoint?.latitude ?? null, p_pickup_longitude: originPoint?.longitude ?? null,
      p_drop_latitude: destinationPoint?.latitude ?? null, p_drop_longitude: destinationPoint?.longitude ?? null,
      p_pickup_place_id: body.pickup_place_id || null, p_drop_place_id: body.drop_place_id || null,
      p_stops: resolvedStops,
    });
    if (bookingError) return json({ error: bookingError.message || "Taxi booking could not be created" }, 400);
    if (!bookingId) return json({ error: "Server did not return a booking ID" }, 500);
    return json({ bookingId, distanceKm, stops: resolvedStops, distanceText: `${(meters / 1000).toFixed(1)} km`, durationText, provider: `${provider}_server_verified` });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Unexpected server error" }, 500);
  }
});

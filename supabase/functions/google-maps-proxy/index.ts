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
  // The approved free Staging project must never invoke billable Google APIs.
  const isFreeStaging = Deno.env.get("SUPABASE_URL")?.includes("skjrjqavyarvvqbuveyn.supabase.co") === true;
  const apiKey = isFreeStaging ? undefined : Deno.env.get("GOOGLE_MAPS_API_KEY");
  const orsKey = Deno.env.get("ORS_API_KEY");
  if (isFreeStaging && !orsKey) console.warn("FREE_STAGING_ROUTE_PROVIDER_NOT_CONFIGURED");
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
    if (!["route", "create_taxi_booking", "publish_verified_personal_route", "publish_verified_sharing_one_way", "publish_sharing_round_trip", "quote_personal_round_trip", "book_personal_round_trip"].includes(action)) return json({ error: "Unsupported action" }, 400);
    const pickup = String(body.pickup || "").trim();
    const drop = String(body.drop || "").trim();
    if (!pickup || !drop || pickup.length > 300 || drop.length > 300) return json({ error: "Valid pickup and drop are required" }, 400);
    const stops = Array.isArray(body.stops) ? body.stops : [];
    if (stops.length > 2) return json({ error: "अधिकतम 2 बीच के Stops जोड़ सकते हैं।" }, 400);
    const cleanStops = stops.map((s: any) => ({ address: String(s?.address || "").trim(), place_id: String(s?.place_id || "").trim(), latitude: s?.latitude ?? null, longitude: s?.longitude ?? null }));
    if (cleanStops.some((s: any) => !s.address || s.address.length > 300 || ((s.latitude === null) !== (s.longitude === null)) || (s.latitude !== null && !validPoint(s.latitude, s.longitude)))) return json({ error: "किसी Stop की लोकेशन सही नहीं है।" }, 400);
    if ((["publish_sharing_round_trip","publish_verified_sharing_one_way","publish_verified_personal_route"].includes(action) || (action === "create_taxi_booking" && String(body.booking_type || "") !== "outstation_personal")) && cleanStops.length) return json({ error: "बीच के Stops केवल Outstation Personal में जोड़ें।" }, 400);
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const adminClient = serviceRoleKey ? createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } }) : null;
    // No provider request is useful when this operation requires certified
    // geographic boundaries and none exist. This preflight never replaces the
    // exact point-in-polygon checks below, and does not expose area records.
    const needsVerifiedArea = ['publish_sharing_round_trip','quote_personal_round_trip','book_personal_round_trip','publish_verified_sharing_one_way','publish_verified_personal_route'].includes(action) ||
      (action==='route' && body.resolve_pickup_area===true);
    if (needsVerifiedArea) {
      if(!adminClient)return json({error:'Service area verification unavailable',code:'ROUTE_AREA_READINESS_UNAVAILABLE'},503);
      const {count,error}=await adminClient.from('service_areas').select('id',{count:'exact',head:true}).eq('active',true).not('boundary_geojson','is',null);
      if(error||count===null)return json({error:'Service area verification unavailable',code:'ROUTE_AREA_READINESS_UNAVAILABLE'},503);
      if(count===0)return json({error:'Service area boundaries are not verified',code:'PICKUP_AREA_VERIFICATION_UNAVAILABLE'},503);
    }
    async function routeFor(body: any, pickup: string, drop: string, cleanStops: any[]) {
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
      if (!orsKey) return json({ error: isFreeStaging ? "Testing में मुफ्त road route सेवा अभी configured नहीं है।" : "Google Routes उपलब्ध नहीं है और ORS_API_KEY भी Supabase secrets में सेट नहीं है।", code: "ROUTE_PROVIDER_NOT_CONFIGURED" }, 503);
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
    return { distanceKm, durationText, durationMinutes: Math.max(1, Math.ceil(seconds / 60)), meters, provider, routeGeometry, originPoint, destinationPoint, resolvedStops };
    }
    const outbound = await routeFor(body,pickup,drop,cleanStops);
    if (outbound instanceof Response) return outbound;
    const { distanceKm, durationText, durationMinutes, meters, provider, routeGeometry, originPoint, destinationPoint, resolvedStops } = outbound;

    async function verifiedArea(point: any) {
      if (!adminClient || !validPoint(point?.latitude,point?.longitude)) return null;
      const {data,error}=await adminClient.rpc("resolve_round_trip_service_area",{p_lat:point.latitude,p_lng:point.longitude});
      if (error || !data?.id || !data?.district || !data?.locality || !["plain","hilly"].includes(data.area_type)) return null;
      return data;
    }
    if (action === "route") {
      const pickupArea = body.resolve_pickup_area === true ? await verifiedArea(originPoint) : null;
      if (body.resolve_pickup_area === true && !pickupArea) return json({ error: "Pickup का Devbhoomi Safar Service Area अभी सत्यापित नहीं हो सका।", code: "PICKUP_AREA_VERIFICATION_UNAVAILABLE" }, 503);
      return json({ distanceKm, distanceText: `${(meters / 1000).toFixed(1)} km`, durationText, durationMinutes, provider, routeGeometry, originPoint, destinationPoint, stops: resolvedStops, ...(pickupArea ? { pickupArea } : {}) });
    }

    if(action==='publish_verified_personal_route'){
      if(!adminClient)return json({error:'Server booking credentials are not configured'},503);
      const departure=Date.parse(String(body.scheduled_at||''));
      if(!Number.isFinite(departure)||departure<Date.now()+15*60*1000||distanceKm<=0||distanceKm>2000||durationMinutes>2880)return json({error:'Valid future departure and server route required'},400);
      const area=await verifiedArea(originPoint);
      if(!area)return json({error:'Pickup का Devbhoomi Safar Service Area अभी सत्यापित नहीं हो सका।',code:'PICKUP_AREA_VERIFICATION_UNAVAILABLE'},503);
      const {data,error}=await adminClient.rpc('publish_verified_personal_route',{
        p_driver_id:userData.user.id,p_vehicle_id:body.vehicle_id,p_pickup:pickup,p_drop:drop,
        p_pickup_place:String(body.pickup_place_id||`ors:${originPoint.latitude},${originPoint.longitude}`),p_drop_place:String(body.drop_place_id||`ors:${destinationPoint.latitude},${destinationPoint.longitude}`),
        p_pickup_lat:originPoint.latitude,p_pickup_lng:originPoint.longitude,p_drop_lat:destinationPoint.latitude,p_drop_lng:destinationPoint.longitude,
        p_departure:new Date(departure).toISOString(),p_distance:distanceKm,p_minutes:durationMinutes,p_pickup_area:area.id
      });
      if(error||!data)return json({error:error?.message||'Personal route could not be published'},400);
      return json({route_id:data,distanceKm,durationMinutes,provider});
    }

    if (action === 'publish_verified_sharing_one_way') {
      if (!adminClient) return json({error:'Server booking credentials are not configured'},503);
      const departure=Date.parse(String(body.scheduled_at||''));
      if(!Number.isFinite(departure)||departure<Date.now()+2*60*60*1000||distanceKm<=0||distanceKm>2000||durationMinutes>2880) return json({error:'Valid future departure and server route required'},400);
      const area=await verifiedArea(originPoint);
      if(!area) return json({error:'Pickup का Devbhoomi Safar Service Area अभी सत्यापित नहीं हो सका।',code:'PICKUP_AREA_VERIFICATION_UNAVAILABLE'},503);
      const {data,error}=await adminClient.rpc('publish_verified_sharing_one_way',{
        p_driver_id:userData.user.id,p_vehicle_id:body.vehicle_id,p_pickup:pickup,p_drop:drop,p_departure:new Date(departure).toISOString(),
        p_total_seats:Number(body.total_seats),p_distance:distanceKm,p_duration_minutes:durationMinutes,
        p_pickup_lat:originPoint.latitude,p_pickup_lng:originPoint.longitude,p_drop_lat:destinationPoint.latitude,p_drop_lng:destinationPoint.longitude,
        p_pickup_place:String(body.pickup_place_id||`ors:${originPoint.latitude},${originPoint.longitude}`),
        p_drop_place:String(body.drop_place_id||`ors:${destinationPoint.latitude},${destinationPoint.longitude}`),p_pickup_area:area.id
      });
      if(error||!data)return json({error:error?.message||'Sharing departure could not be published'},400);
      return json({trip_id:data,distanceKm,durationMinutes,provider});
    }

    if (["publish_sharing_round_trip", "quote_personal_round_trip", "book_personal_round_trip"].includes(action)) {
      if (!adminClient) return json({error:"Server booking credentials are not configured"},503);
      const outAt=Date.parse(String(body.scheduled_at||"")), returnAt=Date.parse(String(body.return_at||""));
      if (!Number.isFinite(outAt)||!Number.isFinite(returnAt)||outAt<Date.now()||returnAt<outAt+durationMinutes*60000) return json({error:"Return departure must be after the outbound journey",code:"ROUTE_RETURN_TIME_INVALID"},400);
      const outArea=await verifiedArea(originPoint), returnArea=await verifiedArea(destinationPoint);
      if (!outArea||!returnArea) return json({error:"Both pickup and return service areas must be verified",code:"PICKUP_AREA_VERIFICATION_UNAVAILABLE"},503);
      for (const s of resolvedStops) if (!await verifiedArea(s)) return json({error:"Every intermediate stop requires a verified service area",code:"ROUTE_STOP_UNVERIFIED"},422);
      const reverseBody={...body,pickup_latitude:destinationPoint.latitude,pickup_longitude:destinationPoint.longitude,drop_latitude:originPoint.latitude,drop_longitude:originPoint.longitude,pickup_place_id:body.drop_place_id,drop_place_id:body.pickup_place_id,stops:[]};
      const reverse=await routeFor(reverseBody,drop,pickup,[]);
      if (reverse instanceof Response) return reverse;
      if (distanceKm>2000||reverse.distanceKm>2000||durationMinutes>2880||reverse.durationMinutes>2880||returnAt<outAt+durationMinutes*60000) return json({error:"Invalid round-trip distance or time"},400);
      const p_pickup_place=String(body.pickup_place_id||`ors:${originPoint.latitude},${originPoint.longitude}`);
      const p_drop_place=String(body.drop_place_id||`ors:${destinationPoint.latitude},${destinationPoint.longitude}`);
      const p_pickup_lat=originPoint.latitude,p_pickup_lng=originPoint.longitude,p_drop_lat=destinationPoint.latitude,p_drop_lng=destinationPoint.longitude;
      const p_return_at=new Date(returnAt).toISOString();
      if (action==="publish_sharing_round_trip") {
        const {data,error}=await adminClient.rpc("publish_sharing_round_trip",{p_driver_id:userData.user.id,p_vehicle_id:body.vehicle_id,p_pickup:pickup,p_drop:drop,p_outbound_at:new Date(outAt).toISOString(),p_return_at,p_total_seats:Number(body.total_seats),p_outbound_distance:distanceKm,p_return_distance:reverse.distanceKm,p_outbound_minutes:durationMinutes,p_return_minutes:reverse.durationMinutes,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_outbound_area:outArea.id,p_return_area:returnArea.id});
        if(error||!data?.outbound_trip_id||!data?.return_trip_id) return json({error:error?.message||"Round trip could not be published"},400);
        return json(data);
      }
      const vehicleCategory=String(body.vehicle_category||"").trim();
      if(!vehicleCategory||vehicleCategory.length>40||["auto","bike","scooter"].includes(vehicleCategory.toLowerCase())) return json({error:"Valid Personal Taxi category required"},400);
      const args={p_customer_id:userData.user.id,p_vehicle_category:vehicleCategory,p_pickup:pickup,p_drop:drop,p_departure:new Date(outAt).toISOString(),p_return_at,p_out_distance:distanceKm,p_return_distance:reverse.distanceKm,p_out_minutes:durationMinutes,p_return_minutes:reverse.durationMinutes,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng};
      const {data,error}= action==="quote_personal_round_trip" ? await adminClient.rpc("quote_personal_round_trip_server",args) : await adminClient.rpc("book_personal_round_trip_server",{...args,p_pickup_place,p_drop_place,p_distance_source:provider === "google_maps" ? "google_maps_server_verified" : "openrouteservice_server_verified",p_stops:resolvedStops.map(s=>({...s,place_id:s.place_id||`ors:${s.latitude},${s.longitude}`})),p_expected_availability:body.expected_availability,p_expected_total:body.expected_total});
      if(error||!data) return json({error:error?.message||"Personal round trip unavailable"},400);
      return json(data);
    }

    const bookingType = String(body.booking_type || "");
    const vehicleCategory = String(body.vehicle_category || "").trim();
    const scheduledAt = String(body.scheduled_at || "");
    const scheduledMs = Date.parse(scheduledAt);
    if (!["local", "outstation_personal"].includes(bookingType) || !vehicleCategory || vehicleCategory.length > 40 || !Number.isFinite(scheduledMs) || scheduledMs < Date.now() - 5 * 60 * 1000 || distanceKm > 2000) return json({ error: "Invalid taxi booking details or route distance" }, 400);
    if (!adminClient) return json({ error: "Server booking credentials are not configured" }, 503);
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

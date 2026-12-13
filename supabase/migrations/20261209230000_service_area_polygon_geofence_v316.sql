-- v316: strict fail-closed GeoJSON Polygon geofence and Admin Owner editor support.
-- Coordinates use GeoJSON order [longitude, latitude]. Boundaries must be supplied from
-- authoritative/surveyed data; this migration deliberately does not invent polygons.
ALTER TABLE public.service_areas ADD COLUMN IF NOT EXISTS boundary_geojson jsonb;

CREATE OR REPLACE FUNCTION public.service_area_contains_point(
  p_geojson jsonb, p_latitude double precision, p_longitude double precision
) RETURNS boolean
LANGUAGE plpgsql IMMUTABLE STRICT SET search_path TO 'public','pg_temp'
AS $function$
DECLARE
  v_ring jsonb; v_coord jsonb; v_i integer; v_j integer; v_n integer;
  v_inside boolean; v_outer_inside boolean := false; v_is_outer boolean := true;
  v_xi double precision; v_yi double precision; v_xj double precision; v_yj double precision;
  v_cross double precision; v_minx double precision; v_maxx double precision;
  v_miny double precision; v_maxy double precision; v_on_boundary boolean;
BEGIN
  IF p_latitude NOT BETWEEN -90 AND 90 OR p_longitude NOT BETWEEN -180 AND 180
     OR jsonb_typeof(p_geojson) <> 'object' OR p_geojson->>'type' <> 'Polygon'
     OR jsonb_typeof(p_geojson->'coordinates') <> 'array'
     OR jsonb_array_length(p_geojson->'coordinates') = 0 THEN RETURN false; END IF;
  FOR v_ring IN SELECT value FROM jsonb_array_elements(p_geojson->'coordinates') LOOP
    IF jsonb_typeof(v_ring) <> 'array' OR jsonb_array_length(v_ring) < 4 THEN RETURN false; END IF;
    v_n := jsonb_array_length(v_ring);
    -- GeoJSON linear rings must be closed.
    IF v_ring->0 <> v_ring->(v_n-1) THEN RETURN false; END IF;
    v_inside := false; v_on_boundary := false; v_j := v_n;
    FOR v_i IN 1..v_n LOOP
      v_coord := v_ring->(v_i-1);
      IF jsonb_typeof(v_coord) <> 'array' OR jsonb_array_length(v_coord) < 2
         OR jsonb_typeof(v_coord->0) <> 'number' OR jsonb_typeof(v_coord->1) <> 'number' THEN RETURN false; END IF;
      v_xi := (v_coord->>0)::double precision; v_yi := (v_coord->>1)::double precision;
      v_xj := ((v_ring->(v_j-1))->>0)::double precision; v_yj := ((v_ring->(v_j-1))->>1)::double precision;
      IF v_xi NOT BETWEEN -180 AND 180 OR v_xj NOT BETWEEN -180 AND 180
         OR v_yi NOT BETWEEN -90 AND 90 OR v_yj NOT BETWEEN -90 AND 90 THEN RETURN false; END IF;
      -- A point exactly on a polygon edge is considered inside the outer ring.
      v_cross := (p_longitude-v_xi)*(v_yj-v_yi) - (p_latitude-v_yi)*(v_xj-v_xi);
      v_minx := least(v_xi,v_xj); v_maxx := greatest(v_xi,v_xj);
      v_miny := least(v_yi,v_yj); v_maxy := greatest(v_yi,v_yj);
      IF abs(v_cross) < 1e-10 AND p_longitude BETWEEN v_minx-1e-10 AND v_maxx+1e-10
         AND p_latitude BETWEEN v_miny-1e-10 AND v_maxy+1e-10 THEN
        v_on_boundary := true;
      ELSIF ((v_yi > p_latitude) <> (v_yj > p_latitude))
        AND p_longitude < ((v_xj-v_xi)*(p_latitude-v_yi)/NULLIF(v_yj-v_yi,0)+v_xi) THEN
        v_inside := NOT v_inside;
      END IF;
      v_j := v_i;
    END LOOP;
    IF v_is_outer THEN v_outer_inside := (v_inside OR v_on_boundary); v_is_outer := false;
    ELSIF v_inside OR v_on_boundary THEN RETURN false; -- a point in/on a hole is outside
    END IF;
  END LOOP;
  RETURN v_outer_inside;
EXCEPTION WHEN others THEN RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.service_area_polygon_is_valid(p_geojson jsonb)
RETURNS boolean
LANGUAGE plpgsql IMMUTABLE STRICT SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_ring jsonb; v_coord jsonb; v_n integer; v_i integer;
        v_lon double precision; v_lat double precision;
BEGIN
  IF jsonb_typeof(p_geojson)<>'object' OR p_geojson->>'type'<>'Polygon'
     OR jsonb_typeof(p_geojson->'coordinates')<>'array'
     OR jsonb_array_length(p_geojson->'coordinates')=0 THEN RETURN false; END IF;
  FOR v_ring IN SELECT value FROM jsonb_array_elements(p_geojson->'coordinates') LOOP
    IF jsonb_typeof(v_ring)<>'array' OR jsonb_array_length(v_ring)<4 THEN RETURN false; END IF;
    v_n:=jsonb_array_length(v_ring);
    IF v_ring->0 <> v_ring->(v_n-1) THEN RETURN false; END IF;
    FOR v_i IN 1..v_n LOOP
      v_coord:=v_ring->(v_i-1);
      IF jsonb_typeof(v_coord)<>'array' OR jsonb_array_length(v_coord)<2
         OR jsonb_typeof(v_coord->0)<>'number' OR jsonb_typeof(v_coord->1)<>'number' THEN RETURN false; END IF;
      v_lon:=(v_coord->>0)::double precision; v_lat:=(v_coord->>1)::double precision;
      IF v_lon NOT BETWEEN -180 AND 180 OR v_lat NOT BETWEEN -90 AND 90 THEN RETURN false; END IF;
    END LOOP;
  END LOOP;
  RETURN true;
EXCEPTION WHEN others THEN RETURN false;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_owner_set_service_area_boundary(
  p_area_id uuid, p_boundary_geojson jsonb
) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN RAISE EXCEPTION 'Service area management permission required'; END IF;
  IF p_area_id IS NULL OR p_boundary_geojson IS NULL OR NOT public.service_area_polygon_is_valid(p_boundary_geojson) THEN
    RAISE EXCEPTION 'A valid closed GeoJSON Polygon boundary is required';
  END IF;
  UPDATE public.service_areas SET boundary_geojson=p_boundary_geojson, updated_at=now() WHERE id=p_area_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Service area not found'; END IF;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_owner_set_service_area_boundary(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_owner_set_service_area_boundary(uuid,jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_taxi_booking_with_quote_server_multistop(
 p_customer_id uuid,p_booking_type text,p_vehicle_category text,p_pickup text,p_drop_location text,
 p_scheduled_at timestamptz,p_distance_km numeric,p_distance_source text,
 p_pickup_latitude double precision DEFAULT NULL,p_pickup_longitude double precision DEFAULT NULL,
 p_drop_latitude double precision DEFAULT NULL,p_drop_longitude double precision DEFAULT NULL,
 p_pickup_place_id text DEFAULT NULL,p_drop_place_id text DEFAULT NULL,p_stops jsonb DEFAULT '[]'::jsonb
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_id uuid; v_stops jsonb:=coalesce(p_stops,'[]'::jsonb); v_stop jsonb;
        v_area public.service_areas%ROWTYPE; v_lat double precision; v_lon double precision;
        v_matches integer; v_best_length integer;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Server-side booking creation only'; END IF;
 IF jsonb_typeof(v_stops)<>'array' OR jsonb_array_length(v_stops)>2 THEN RAISE EXCEPTION 'At most 2 ordered route stops are allowed'; END IF;
 IF p_booking_type<>'outstation_personal' AND jsonb_array_length(v_stops)>0 THEN RAISE EXCEPTION 'Intermediate stops are only supported for Outstation Personal'; END IF;
 FOR v_stop IN SELECT value FROM jsonb_array_elements(v_stops) LOOP
  IF jsonb_typeof(v_stop)<>'object' OR nullif(trim(v_stop->>'address'),'') IS NULL
   OR length(v_stop->>'address')>300 OR length(coalesce(v_stop->>'place_id',''))>300
   OR v_stop->>'latitude' IS NULL OR v_stop->>'longitude' IS NULL THEN
    RAISE EXCEPTION 'Stop address and GPS coordinates are required';
  END IF;
  BEGIN v_lat := (v_stop->>'latitude')::double precision; v_lon := (v_stop->>'longitude')::double precision;
  EXCEPTION WHEN others THEN RAISE EXCEPTION 'Invalid route stop GPS coordinates'; END;
  IF v_lat NOT BETWEEN -90 AND 90 OR v_lon NOT BETWEEN -180 AND 180 THEN RAISE EXCEPTION 'Invalid route stop GPS coordinates'; END IF;
  -- Match a locality as a comma-separated address component (or component followed by a space),
  -- then fail closed if equally specific localities are ambiguous.
  SELECT max(length(sa.locality)), count(*) FILTER (WHERE length(sa.locality)=(
    SELECT max(length(sa2.locality)) FROM public.service_areas sa2 WHERE sa2.active=true
      AND EXISTS (SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
                  WHERE trim(part)=lower(trim(sa2.locality)) OR left(trim(part),length(trim(sa2.locality))+1)=lower(trim(sa2.locality))||' ')
      AND EXISTS (SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
                  WHERE trim(part)=lower(trim(sa2.district)) OR left(trim(part),length(trim(sa2.district))+1)=lower(trim(sa2.district))||' ')
  )) INTO v_best_length, v_matches
  FROM public.service_areas sa WHERE sa.active=true AND EXISTS (
    SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
    WHERE trim(part)=lower(trim(sa.locality)) OR left(trim(part),length(trim(sa.locality))+1)=lower(trim(sa.locality))||' '
  ) AND EXISTS (
    SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
    WHERE trim(part)=lower(trim(sa.district)) OR left(trim(part),length(trim(sa.district))+1)=lower(trim(sa.district))||' '
  );
  IF v_best_length IS NULL THEN RAISE EXCEPTION 'Route stop locality is not enabled in Admin service areas: %',v_stop->>'address'; END IF;
  IF v_matches<>1 THEN RAISE EXCEPTION 'Route stop locality is ambiguous; select a full verified address'; END IF;
  SELECT * INTO v_area FROM public.service_areas sa WHERE sa.active=true AND length(sa.locality)=v_best_length
   AND EXISTS (SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
    WHERE trim(part)=lower(trim(sa.locality)) OR left(trim(part),length(trim(sa.locality))+1)=lower(trim(sa.locality))||' ')
   AND EXISTS (SELECT 1 FROM unnest(string_to_array(lower(v_stop->>'address'),',')) part
    WHERE trim(part)=lower(trim(sa.district)) OR left(trim(part),length(trim(sa.district))+1)=lower(trim(sa.district))||' ')
   LIMIT 1;
  IF v_area.boundary_geojson IS NULL THEN RAISE EXCEPTION 'GPS polygon boundary is not configured for service area: %',v_area.locality; END IF;
  IF NOT public.service_area_contains_point(v_area.boundary_geojson,v_lat,v_lon) THEN
    RAISE EXCEPTION 'Route stop GPS point is outside the active service area: %',v_area.locality;
  END IF;
 END LOOP;
 v_id:=public.create_taxi_booking_with_quote_server(p_customer_id,p_booking_type,p_vehicle_category,p_pickup,p_drop_location,
  p_scheduled_at,p_distance_km,p_distance_source,p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_pickup_place_id,p_drop_place_id);
 UPDATE public.bookings SET route_stops=v_stops WHERE id=v_id;
 RETURN v_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) TO service_role;

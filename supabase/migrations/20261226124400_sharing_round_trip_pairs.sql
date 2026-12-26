-- Additive sharing round-trip publication: two independently bookable departures.
-- Reuses existing fare, approval, seat-inventory and service-area RPCs.
CREATE TABLE IF NOT EXISTS private.sharing_round_trip_pairs (
  outbound_trip_id uuid PRIMARY KEY REFERENCES public.shared_taxi_trips(id),
  return_trip_id uuid NOT NULL UNIQUE REFERENCES public.shared_taxi_trips(id),
  outbound_duration_minutes integer NOT NULL CHECK (outbound_duration_minutes BETWEEN 1 AND 2880),
  return_duration_minutes integer NOT NULL CHECK (return_duration_minutes BETWEEN 1 AND 2880),
  CHECK (outbound_trip_id <> return_trip_id)
);
ALTER TABLE private.sharing_round_trip_pairs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.sharing_round_trip_pairs FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.round_trip_contains_point(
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


REVOKE ALL ON FUNCTION private.round_trip_contains_point(jsonb,double precision,double precision) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.resolve_round_trip_service_area(p_lat double precision,p_lng double precision)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_area public.service_areas%ROWTYPE; v_count integer;
BEGIN
 IF coalesce(auth.jwt()->>'role','') <> 'service_role' THEN RAISE EXCEPTION 'Server verification only'; END IF;
 IF p_lat IS NULL OR p_lng IS NULL OR p_lat NOT BETWEEN -90 AND 90 OR p_lng NOT BETWEEN -180 AND 180 THEN RAISE EXCEPTION 'Valid GPS coordinates required'; END IF;
 SELECT count(*) INTO v_count FROM public.service_areas a WHERE a.active AND a.area_type IN ('plain','hilly') AND private.round_trip_contains_point(a.boundary_geojson,p_lat,p_lng);
 IF v_count <> 1 THEN RAISE EXCEPTION 'A unique configured Pickup Service Area boundary is required'; END IF;
 SELECT * INTO v_area FROM public.service_areas a WHERE a.active AND a.area_type IN ('plain','hilly') AND private.round_trip_contains_point(a.boundary_geojson,p_lat,p_lng);
 RETURN jsonb_build_object('id',v_area.id,'district',v_area.district,'locality',v_area.locality,'area_type',v_area.area_type);
END $$;
REVOKE ALL ON FUNCTION public.resolve_round_trip_service_area(double precision,double precision) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_round_trip_service_area(double precision,double precision) TO service_role;

-- Exclusive interval guards. Unknown duration for legacy Sharing departures is
-- deliberately conservative; no road duration is inferred from a fare.
CREATE OR REPLACE FUNCTION private.round_trip_lock(p_driver uuid,p_vehicle uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
 IF p_driver IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended(p_driver::text,913)); END IF;
 IF p_vehicle IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended(p_vehicle::text,914)); END IF;
END $$;
REVOKE ALL ON FUNCTION private.round_trip_lock(uuid,uuid) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.round_trip_conflicts(p_driver uuid,p_vehicle uuid,p_start timestamptz,p_end timestamptz,
 p_exclude_booking uuid,p_exclude_trip uuid,p_exclude_route uuid,p_include_legacy boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
 IF p_start IS NULL OR p_end IS NULL OR p_end<=p_start THEN RAISE EXCEPTION 'Invalid reservation interval'; END IF;
 RETURN EXISTS (
  SELECT 1 FROM public.bookings b
  WHERE b.id IS DISTINCT FROM p_exclude_booking AND b.status IN ('pending','accepted','driver_arriving','ongoing')
   AND (coalesce(b.driver_id,nullif(b.fare_snapshot->>'driver_id','')::uuid)=p_driver OR b.registered_driver_id=p_driver OR coalesce(b.vehicle_id,nullif(b.fare_snapshot->>'vehicle_id','')::uuid)=p_vehicle)
   AND (p_include_legacy OR b.fare_snapshot->'round_trip' IS NOT NULL)
   AND (b.status='ongoing' OR tstzrange(least(b.scheduled_at,coalesce((b.fare_snapshot->'round_trip'->>'reserved_from')::timestamptz,b.scheduled_at)), greatest(b.scheduled_at+interval '1 minute',
      coalesce((b.fare_snapshot->'round_trip'->>'return_end_at')::timestamptz,
        b.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(b.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)))),'[)') && tstzrange(p_start,p_end,'[)'))
 ) OR EXISTS (
  SELECT 1 FROM private.sharing_round_trip_pairs pair
  JOIN public.shared_taxi_trips o ON o.id=pair.outbound_trip_id
  JOIN public.shared_taxi_trips r ON r.id=pair.return_trip_id
  WHERE (o.driver_id=p_driver OR o.vehicle_id=p_vehicle) AND (o.status IN ('scheduled','started') OR r.status IN ('scheduled','started'))
   AND (p_exclude_trip IS NULL OR p_exclude_trip NOT IN (o.id,r.id))
   AND (o.status='started' OR r.status='started' OR tstzrange(o.departure_at,r.departure_at+make_interval(mins=>pair.return_duration_minutes),'[)') && tstzrange(p_start,p_end,'[)'))
 ) OR (p_include_legacy AND EXISTS (
  SELECT 1 FROM public.shared_taxi_trips t
  WHERE t.id IS DISTINCT FROM p_exclude_trip AND (t.driver_id=p_driver OR t.vehicle_id=p_vehicle) AND t.status IN ('scheduled','started')
   AND NOT EXISTS (SELECT 1 FROM private.sharing_round_trip_pairs p WHERE t.id IN (p.outbound_trip_id,p.return_trip_id))
   AND (t.status='started' OR tstzrange(t.departure_at,t.departure_at+interval '48 hours','[)') && tstzrange(p_start,p_end,'[)'))
 )) OR (p_include_legacy AND EXISTS (
  SELECT 1 FROM public.driver_personal_outstation_routes r
  WHERE r.active AND r.id IS DISTINCT FROM p_exclude_route AND (r.driver_id=p_driver OR r.vehicle_id=p_vehicle)
   AND tstzrange(r.departure_at,r.departure_at+make_interval(mins=>greatest(1,r.route_duration_minutes)),'[)') && tstzrange(p_start,p_end,'[)')
 ));
END $$;
REVOKE ALL ON FUNCTION private.round_trip_conflicts(uuid,uuid,timestamptz,timestamptz,uuid,uuid,uuid,boolean) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.guard_sharing_round_trip_departure() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_start timestamptz:=NEW.departure_at; v_end timestamptz; v_pair record;
BEGIN
 IF NEW.status NOT IN ('scheduled','started') THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' AND NEW.departure_at IS NOT DISTINCT FROM OLD.departure_at AND NEW.driver_id IS NOT DISTINCT FROM OLD.driver_id AND NEW.vehicle_id IS NOT DISTINCT FROM OLD.vehicle_id AND NEW.status IS NOT DISTINCT FROM OLD.status THEN RETURN NEW; END IF;
 PERFORM private.round_trip_lock(NEW.driver_id,NEW.vehicle_id);
 SELECT p.*,o.departure_at outbound_at,o.status outbound_status,r.departure_at return_at INTO v_pair FROM private.sharing_round_trip_pairs p JOIN public.shared_taxi_trips o ON o.id=p.outbound_trip_id JOIN public.shared_taxi_trips r ON r.id=p.return_trip_id WHERE NEW.id IN (p.outbound_trip_id,p.return_trip_id);
 IF FOUND THEN
  IF TG_OP='UPDATE' AND (NEW.departure_at IS DISTINCT FROM OLD.departure_at OR NEW.driver_id IS DISTINCT FROM OLD.driver_id OR NEW.vehicle_id IS DISTINCT FROM OLD.vehicle_id) THEN RAISE EXCEPTION 'Linked Sharing trip schedule is immutable'; END IF;
  IF NEW.status='started' AND NEW.id=v_pair.return_trip_id AND (v_pair.outbound_status NOT IN ('completed','cancelled') OR now()<v_pair.return_at) THEN RAISE EXCEPTION 'Return trip can start only after outbound completion and return departure time'; END IF;
  v_start:=v_pair.outbound_at;v_end:=v_pair.return_at+make_interval(mins=>v_pair.return_duration_minutes);
 ELSIF coalesce(auth.jwt()->>'role','')='service_role' AND nullif(current_setting('dsafar.verified_round_trip_end',true),'') IS NOT NULL THEN
  v_end:=current_setting('dsafar.verified_round_trip_end',true)::timestamptz;
 ELSE v_end:=NEW.departure_at+interval '48 hours'; END IF;
 IF private.round_trip_conflicts(NEW.driver_id,NEW.vehicle_id,v_start,v_end,NULL,NEW.id,NULL,false) THEN RAISE EXCEPTION 'Departure conflicts with an existing round-trip reservation'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_sharing_round_trip_departure() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER sharing_round_trip_departure_guard BEFORE INSERT OR UPDATE OF departure_at,driver_id,vehicle_id,status ON public.shared_taxi_trips FOR EACH ROW EXECUTE FUNCTION private.guard_sharing_round_trip_departure();
CREATE OR REPLACE FUNCTION private.guard_personal_round_trip_route() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
 IF NOT NEW.active THEN RETURN NEW; END IF;
 PERFORM private.round_trip_lock(NEW.driver_id,NEW.vehicle_id);
 IF private.round_trip_conflicts(NEW.driver_id,NEW.vehicle_id,NEW.departure_at,NEW.departure_at+make_interval(mins=>greatest(1,NEW.route_duration_minutes)),NULL,NULL,NEW.id,false) THEN RAISE EXCEPTION 'Route conflicts with an existing round-trip reservation'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_personal_round_trip_route() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER personal_round_trip_route_guard BEFORE INSERT OR UPDATE OF departure_at,route_duration_minutes,driver_id,vehicle_id,active ON public.driver_personal_outstation_routes FOR EACH ROW EXECUTE FUNCTION private.guard_personal_round_trip_route();
CREATE OR REPLACE FUNCTION private.guard_round_trip_booking() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_driver uuid; v_vehicle uuid; v_end timestamptz; v_round boolean; v_booked_driver uuid;
BEGIN
 v_round:=NEW.fare_snapshot->'round_trip' IS NOT NULL;
 IF v_round AND (TG_OP='INSERT' OR OLD.fare_snapshot->'round_trip' IS NULL) AND coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Server verified reservation required'; END IF;
 IF TG_OP='UPDATE' AND OLD.fare_snapshot->'round_trip' IS NOT NULL THEN
  IF NEW.fare_snapshot->'round_trip' IS DISTINCT FROM OLD.fare_snapshot->'round_trip' THEN RAISE EXCEPTION 'Round-trip reservation details cannot be changed'; END IF;
  IF NEW.status='completed' AND OLD.status IS DISTINCT FROM NEW.status AND now()<(NEW.fare_snapshot->'round_trip'->>'return_at')::timestamptz THEN RAISE EXCEPTION 'Return departure has not started'; END IF;
 END IF;
 IF NEW.status NOT IN ('pending','accepted','driver_arriving','ongoing') THEN RETURN NEW; END IF;
 v_booked_driver:=nullif(NEW.fare_snapshot->>'driver_id','')::uuid;
 v_driver:=coalesce(NEW.driver_id,v_booked_driver); v_vehicle:=coalesce(NEW.vehicle_id,nullif(NEW.fare_snapshot->>'vehicle_id','')::uuid);
 IF v_driver IS NULL OR v_vehicle IS NULL THEN RETURN NEW; END IF;
 v_end:=coalesce((NEW.fare_snapshot->'round_trip'->>'return_end_at')::timestamptz,NEW.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(NEW.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)));
 PERFORM private.round_trip_lock(v_driver,v_vehicle);
 IF v_round AND v_booked_driver IS DISTINCT FROM v_driver THEN
  -- Replacement-driver coverage must span the entire return reservation.
  IF NOT private.replacement_operator_covers_ride(v_driver,v_vehicle,greatest(now(),NEW.scheduled_at),v_end) THEN RAISE EXCEPTION 'Replacement driver must cover the entire round trip'; END IF;
 END IF;
 IF private.round_trip_conflicts(v_driver,v_vehicle,least(NEW.scheduled_at,coalesce((NEW.fare_snapshot->'round_trip'->>'reserved_from')::timestamptz,NEW.scheduled_at)),v_end,NEW.id,NULL,nullif(NEW.fare_snapshot->>'availability_id','')::uuid,v_round) THEN RAISE EXCEPTION 'Booking conflicts with an existing round-trip reservation'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_round_trip_booking() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER taxi_round_trip_booking_guard BEFORE INSERT OR UPDATE OF driver_id,vehicle_id,status,fare_snapshot,scheduled_at ON public.bookings FOR EACH ROW EXECUTE FUNCTION private.guard_round_trip_booking();

CREATE OR REPLACE FUNCTION private.publish_sharing_round_trip(
  p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop text, p_outbound_at timestamptz,
  p_return_at timestamptz, p_total_seats integer, p_outbound_distance numeric,
  p_return_distance numeric, p_outbound_minutes integer, p_return_minutes integer,
  p_pickup_lat double precision, p_pickup_lng double precision,
  p_drop_lat double precision, p_drop_lng double precision,
  p_pickup_place text, p_drop_place text, p_outbound_area uuid, p_return_area uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_out uuid; v_return uuid; v_driver uuid := p_driver_id;
BEGIN
  IF coalesce(auth.jwt()->>'role','') <> 'service_role' OR v_driver IS NULL THEN RAISE EXCEPTION 'Server verified driver required'; END IF;
  PERFORM set_config('request.jwt.claim.sub',v_driver::text,true);
  IF auth.uid() IS DISTINCT FROM v_driver THEN RAISE EXCEPTION 'Driver identity mismatch'; END IF;
  IF p_outbound_at IS NULL OR p_return_at IS NULL OR p_outbound_minutes IS NULL
     OR p_return_minutes IS NULL OR p_outbound_minutes NOT BETWEEN 1 AND 2880
     OR p_return_minutes NOT BETWEEN 1 AND 2880
     OR p_outbound_at < now() + interval '2 hours'
     OR p_return_at < p_outbound_at + make_interval(mins=>p_outbound_minutes) THEN
    RAISE EXCEPTION 'Return departure must be after the verified outbound journey';
  END IF;
  IF p_outbound_area IS NULL OR p_return_area IS NULL OR
     (public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng)->>'id')::uuid IS DISTINCT FROM p_outbound_area OR
     (public.resolve_round_trip_service_area(p_drop_lat,p_drop_lng)->>'id')::uuid IS DISTINCT FROM p_return_area THEN
    RAISE EXCEPTION 'Both pickup service areas must be verified';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.vehicles
    WHERE id=p_vehicle_id AND driver_id=v_driver AND active AND verification_status='approved'
    AND rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required'; END IF;
  -- Serialize publication for this driver, including ordinary departures.
  PERFORM private.round_trip_lock(v_driver,p_vehicle_id);
  IF private.round_trip_conflicts(v_driver,p_vehicle_id,p_outbound_at,p_return_at+make_interval(mins=>p_return_minutes),NULL,NULL,NULL,true) THEN RAISE EXCEPTION 'An existing driver or vehicle reservation conflicts with this round trip'; END IF;
  PERFORM set_config('dsafar.verified_round_trip_end',(p_return_at+make_interval(mins=>p_return_minutes))::text,true);
  v_out := public.create_sharing_trip_from_approved_seat_layout(
    p_vehicle_id,p_pickup,p_drop,p_outbound_at,p_total_seats,p_outbound_distance,
    p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_outbound_area);
  v_return := public.create_sharing_trip_from_approved_seat_layout(
    p_vehicle_id,p_drop,p_pickup,p_return_at,p_total_seats,p_return_distance,
    p_drop_lat,p_drop_lng,p_pickup_lat,p_pickup_lng,p_drop_place,p_pickup_place,p_return_area);
  INSERT INTO private.sharing_round_trip_pairs VALUES(v_out,v_return,p_outbound_minutes,p_return_minutes);
  PERFORM set_config('dsafar.verified_round_trip_end','',true);
  RETURN jsonb_build_object('outbound_trip_id',v_out,'return_trip_id',v_return);
END $$;
REVOKE ALL ON FUNCTION private.publish_sharing_round_trip(uuid,uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.publish_sharing_round_trip(uuid,uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.publish_sharing_round_trip(
  p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop text, p_outbound_at timestamptz,
  p_return_at timestamptz, p_total_seats integer, p_outbound_distance numeric,
  p_return_distance numeric, p_outbound_minutes integer, p_return_minutes integer,
  p_pickup_lat double precision, p_pickup_lng double precision,
  p_drop_lat double precision, p_drop_lng double precision,
  p_pickup_place text, p_drop_place text, p_outbound_area uuid, p_return_area uuid
) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$
  SELECT private.publish_sharing_round_trip($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19)
$$;
REVOKE ALL ON FUNCTION public.publish_sharing_round_trip(uuid,uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.publish_sharing_round_trip(uuid,uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) TO service_role;

-- Return only pairs whose two legs are currently displayed by the existing customer RPC.
-- A return-only passenger still sees the return leg in the unchanged one-way result.
CREATE OR REPLACE FUNCTION private.list_available_sharing_round_trips() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  WITH trips AS MATERIALIZED (SELECT * FROM public.customer_list_available_sharing_trips())
  SELECT coalesce(jsonb_agg(jsonb_build_object('outbound',to_jsonb(o),'return',to_jsonb(r)) ORDER BY o.departure_at),'[]'::jsonb)
  INTO v_result FROM private.sharing_round_trip_pairs p
  JOIN trips o ON o.id=p.outbound_trip_id JOIN trips r ON r.id=p.return_trip_id;
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION private.list_available_sharing_round_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.list_available_sharing_round_trips() TO authenticated;
CREATE OR REPLACE FUNCTION public.list_available_sharing_round_trips() RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$ SELECT private.list_available_sharing_round_trips() $$;
REVOKE ALL ON FUNCTION public.list_available_sharing_round_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.list_available_sharing_round_trips() TO authenticated;

CREATE OR REPLACE FUNCTION private.list_my_sharing_round_trip_links() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('outbound_trip_id',o.id,'return_trip_id',r.id,
    'outbound_at',o.departure_at,'return_at',r.departure_at)),'[]'::jsonb) INTO v_result
  FROM private.sharing_round_trip_pairs p
  JOIN public.shared_taxi_trips o ON o.id=p.outbound_trip_id
  JOIN public.shared_taxi_trips r ON r.id=p.return_trip_id
  WHERE o.driver_id=auth.uid() AND r.driver_id=auth.uid();
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION private.list_my_sharing_round_trip_links() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.list_my_sharing_round_trip_links() TO authenticated;
CREATE OR REPLACE FUNCTION public.list_my_sharing_round_trip_links() RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$ SELECT private.list_my_sharing_round_trip_links() $$;
REVOKE ALL ON FUNCTION public.list_my_sharing_round_trip_links() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.list_my_sharing_round_trip_links() TO authenticated;

-- Reserve both legs together; any failure rolls back both seat requests and passenger rows.
CREATE OR REPLACE FUNCTION private.book_sharing_round_trip(
  p_outbound_id uuid, p_return_id uuid, p_outbound_seats text[], p_return_seats text[],
  p_passengers jsonb, p_pickup_option text, p_home_pickup_address text, p_home_pickup_distance numeric
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_out uuid; v_return uuid; v_return_passengers jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM private.sharing_round_trip_pairs
    WHERE outbound_trip_id=p_outbound_id AND return_trip_id=p_return_id) THEN
    RAISE EXCEPTION 'Published round-trip pair not found'; END IF;
  IF coalesce(cardinality(p_outbound_seats),0)<1 OR cardinality(p_outbound_seats) IS DISTINCT FROM cardinality(p_return_seats) THEN
    RAISE EXCEPTION 'Select the same number of seats in both directions'; END IF;
  IF (SELECT count(DISTINCT x) FROM unnest(p_outbound_seats) x)<>cardinality(p_outbound_seats) OR (SELECT count(DISTINCT x) FROM unnest(p_return_seats) x)<>cardinality(p_return_seats) THEN RAISE EXCEPTION 'Select distinct seats on each leg'; END IF;
  IF jsonb_typeof(p_passengers) IS DISTINCT FROM 'array' OR jsonb_array_length(p_passengers)<>cardinality(p_outbound_seats) THEN RAISE EXCEPTION 'Passenger details required for every seat'; END IF;
  SELECT jsonb_agg(x.p || jsonb_build_object('seat_code',p_return_seats[array_position(p_outbound_seats,x.p->>'seat_code')]) ORDER BY x.ord)
  INTO v_return_passengers FROM jsonb_array_elements(p_passengers) WITH ORDINALITY AS x(p,ord);
  v_out:=public.book_sharing_seat_numbers_with_passengers(p_outbound_id,p_outbound_seats,p_passengers,
    p_pickup_option,p_home_pickup_address,p_home_pickup_distance);
  v_return:=public.book_sharing_seat_numbers_with_passengers(p_return_id,p_return_seats,v_return_passengers,'self',NULL,NULL);
  RETURN jsonb_build_object('outbound_booking_id',v_out,'return_booking_id',v_return);
END $$;
REVOKE ALL ON FUNCTION private.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) TO authenticated;
CREATE OR REPLACE FUNCTION public.book_sharing_round_trip(
  p_outbound_id uuid, p_return_id uuid, p_outbound_seats text[], p_return_seats text[],
  p_passengers jsonb, p_pickup_option text, p_home_pickup_address text, p_home_pickup_distance numeric
) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$
  SELECT private.book_sharing_round_trip($1,$2,$3,$4,$5,$6,$7,$8)
$$;
REVOKE ALL ON FUNCTION public.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) TO authenticated;

-- Existing Staging server function declares local variable id; qualify the existing
-- availability update without replacing any other logic, grants, or policies.
DO $fix$
DECLARE v_def text; v_old text:=$old$UPDATE public.driver_personal_outstation_routes SET active=false,updated_at=now() WHERE id=NULLIF(f->>'availability_id','')::uuid AND active=true$old$;
BEGIN
 SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure) INTO v_def;
 IF strpos(v_def,v_old)>0 THEN
  EXECUTE replace(v_def,v_old,$new$UPDATE public.driver_personal_outstation_routes AS reservation SET active=false,updated_at=now() WHERE reservation.id=NULLIF(f->>'availability_id','')::uuid AND reservation.active=true$new$);
 END IF;
END $fix$;

-- Personal: one exclusive booking, a server-verified return leg, one fare snapshot.
CREATE OR REPLACE FUNCTION public.quote_personal_round_trip_server(
 p_customer_id uuid,p_vehicle_category text,p_pickup text,p_drop text,p_departure timestamptz,p_return_at timestamptz,
 p_out_distance numeric,p_return_distance numeric,p_out_minutes integer,p_return_minutes integer,
 p_pickup_lat double precision,p_pickup_lng double precision,p_drop_lat double precision,p_drop_lng double precision
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_out jsonb; v_out_area jsonb; v_return_area jsonb; v_return_rule public.fare_rules%ROWTYPE;
 v_driver uuid; v_vehicle uuid; v_availability uuid; v_fare_key text; v_out_fare numeric; v_return_original numeric; v_return_fare numeric; v_return_end timestamptz;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_customer_id IS NULL THEN RAISE EXCEPTION 'Server verified customer required'; END IF;
 IF p_out_distance IS NULL OR p_return_distance IS NULL OR p_out_distance NOT BETWEEN 0.01 AND 2000 OR p_return_distance NOT BETWEEN 0.01 AND 2000 OR
  p_out_minutes IS NULL OR p_return_minutes IS NULL OR p_out_minutes NOT BETWEEN 1 AND 2880 OR p_return_minutes NOT BETWEEN 1 AND 2880 OR
  p_departure IS NULL OR p_return_at IS NULL OR p_departure<now() OR p_return_at<p_departure+make_interval(mins=>p_out_minutes) THEN RAISE EXCEPTION 'Invalid outbound or return schedule'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.platform_service_settings WHERE service_key='outstation_taxi' AND enabled) THEN RAISE EXCEPTION 'Personal Taxi service is not available'; END IF;
 v_out_area:=public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng);
 v_return_area:=public.resolve_round_trip_service_area(p_drop_lat,p_drop_lng);
 v_out:=public.customer_quote_personal_outstation_route_fare(p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup,p_vehicle_category,p_out_distance,p_departure,'auto');
 IF v_out->>'terrain' IS DISTINCT FROM v_out_area->>'area_type' THEN RAISE EXCEPTION 'Pickup fare area does not match verified GPS'; END IF;
 v_driver:=(v_out->>'driver_id')::uuid; v_vehicle:=(v_out->>'vehicle_id')::uuid; v_availability:=(v_out->>'availability_id')::uuid;
 IF p_return_at<(v_out->>'driver_departure_at')::timestamptz+make_interval(mins=>p_out_minutes) THEN RAISE EXCEPTION 'Return must begin after the driver outbound journey'; END IF;
 v_return_end:=p_return_at+make_interval(mins=>p_return_minutes);
 IF private.round_trip_conflicts(v_driver,v_vehicle,least(p_departure,(v_out->>'driver_departure_at')::timestamptz),v_return_end,NULL,NULL,v_availability,true) THEN RAISE EXCEPTION 'Vehicle or driver unavailable for the full round trip'; END IF;
 SELECT CASE v.rto_fare_category WHEN 'sadharan' THEN CASE WHEN v.ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END WHEN 'deluxe' THEN CASE WHEN v.ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END WHEN 'luxury' THEN 'luxury_non_ac' WHEN 'super_luxury' THEN 'super_luxury_non_ac' END INTO v_fare_key FROM public.vehicles v WHERE v.id=v_vehicle AND v.driver_id=v_driver AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified;
 IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Vehicle fare classification is unavailable'; END IF;
 SELECT * INTO v_return_rule FROM public.fare_rules f WHERE f.active AND f.area_type=v_return_area->>'area_type' AND lower(f.vehicle_category)=v_fare_key AND f.active_from<=p_return_at ORDER BY f.active_from DESC,f.created_at DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'Return fare rule is not configured'; END IF;
 v_out_fare:=(v_out->>'total_fare')::numeric;
 v_return_original:=greatest(v_return_rule.minimum_fare,v_return_rule.base_fare+v_return_rule.per_km*p_return_distance);
 v_return_fare:=greatest(v_return_rule.minimum_fare,round(v_return_original*(1-coalesce(v_return_rule.discount_percent,0)/100),2));
 RETURN v_out||jsonb_build_object('total_fare',v_out_fare+v_return_fare,'original_fare',(v_out->>'original_fare')::numeric+v_return_original,'discount_amount',(v_out->>'discount_amount')::numeric+v_return_original-v_return_fare,
  'round_trip',jsonb_build_object('return_at',p_return_at,'return_end_at',v_return_end,'outbound_at',p_departure,'reserved_from',least(p_departure,(v_out->>'driver_departure_at')::timestamptz),
    'outbound_duration_minutes',p_out_minutes,'return_duration_minutes',p_return_minutes,'outbound_distance_km',p_out_distance,'return_distance_km',p_return_distance,
    'outbound_fare',v_out_fare,'return_fare',v_return_fare,'outbound_area_id',v_out_area->>'id','return_area_id',v_return_area->>'id','return_terrain',v_return_area->>'area_type','return_rate_per_km',v_return_rule.per_km,'return_discount_percent',v_return_rule.discount_percent));
END $$;
REVOKE ALL ON FUNCTION public.quote_personal_round_trip_server(uuid,text,text,text,timestamptz,timestamptz,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.quote_personal_round_trip_server(uuid,text,text,text,timestamptz,timestamptz,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision) TO service_role;
CREATE OR REPLACE FUNCTION public.book_personal_round_trip_server(
 p_customer_id uuid,p_vehicle_category text,p_pickup text,p_drop text,p_departure timestamptz,p_return_at timestamptz,
 p_out_distance numeric,p_return_distance numeric,p_out_minutes integer,p_return_minutes integer,
 p_pickup_lat double precision,p_pickup_lng double precision,p_drop_lat double precision,p_drop_lng double precision,
 p_pickup_place text,p_drop_place text,p_distance_source text,p_stops jsonb,p_expected_availability uuid,p_expected_total numeric
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_quote jsonb; v_id uuid; v_saved public.bookings%ROWTYPE; v_stop jsonb;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Server verified booking only'; END IF;
 IF p_expected_availability IS NULL OR p_expected_total IS NULL OR p_expected_total<=0 THEN RAISE EXCEPTION 'Confirm a valid round-trip quote first'; END IF;
 IF jsonb_typeof(p_stops) IS DISTINCT FROM 'array' OR jsonb_array_length(p_stops)>2 THEN RAISE EXCEPTION 'Maximum two outbound stops'; END IF;
 FOR v_stop IN SELECT value FROM jsonb_array_elements(p_stops) LOOP
  PERFORM public.resolve_round_trip_service_area((v_stop->>'latitude')::double precision,(v_stop->>'longitude')::double precision);
 END LOOP;
 v_quote:=public.quote_personal_round_trip_server(p_customer_id,p_vehicle_category,p_pickup,p_drop,p_departure,p_return_at,p_out_distance,p_return_distance,p_out_minutes,p_return_minutes,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng);
 IF (v_quote->>'availability_id')::uuid IS DISTINCT FROM p_expected_availability OR (v_quote->>'total_fare')::numeric IS DISTINCT FROM p_expected_total THEN RAISE EXCEPTION 'Round trip fare or vehicle changed; get a new quote'; END IF;
 PERFORM private.round_trip_lock((v_quote->>'driver_id')::uuid,(v_quote->>'vehicle_id')::uuid);
 v_id:=public.create_taxi_booking_with_quote_server_multistop(p_customer_id,'outstation_personal',p_vehicle_category,p_pickup,p_drop,p_departure,p_out_distance,p_distance_source,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_stops);
 SELECT * INTO v_saved FROM public.bookings WHERE id=v_id FOR UPDATE;
 IF v_saved.fare_snapshot->>'availability_id' IS DISTINCT FROM v_quote->>'availability_id' OR v_saved.fare_quote IS DISTINCT FROM (v_quote->'round_trip'->>'outbound_fare')::numeric THEN RAISE EXCEPTION 'Outbound quote changed; get a new round trip quote'; END IF;
 UPDATE public.bookings SET fare_quote=(v_quote->>'total_fare')::numeric,fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)||v_quote WHERE id=v_id;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(v_id,p_customer_id,'round_trip_reserved',v_quote->'round_trip');
 RETURN jsonb_build_object('bookingId',v_id,'fareQuote',v_quote);
END $$;
REVOKE ALL ON FUNCTION public.book_personal_round_trip_server(uuid,text,text,text,timestamptz,timestamptz,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,text,jsonb,uuid,numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.book_personal_round_trip_server(uuid,text,text,text,timestamptz,timestamptz,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,text,jsonb,uuid,numeric) TO service_role;

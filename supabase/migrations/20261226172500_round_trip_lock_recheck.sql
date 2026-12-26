-- Non-destructive Staging migration: serialize route publication in the same lock order and revalidate the complete Personal round-trip quote while holding the shared advisory locks.
-- CREATE OR REPLACE preserves existing function identity and grants. No row/data edits.

CREATE OR REPLACE FUNCTION public.book_personal_round_trip_server(p_customer_id uuid, p_vehicle_category text, p_pickup text, p_drop text, p_departure timestamp with time zone, p_return_at timestamp with time zone, p_out_distance numeric, p_return_distance numeric, p_out_minutes integer, p_return_minutes integer, p_pickup_lat double precision, p_pickup_lng double precision, p_drop_lat double precision, p_drop_lng double precision, p_pickup_place text, p_drop_place text, p_distance_source text, p_stops jsonb, p_expected_availability uuid, p_expected_total numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_quote jsonb; v_id uuid; v_saved public.bookings%ROWTYPE; v_stop jsonb; v_locked_driver uuid; v_locked_vehicle uuid;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Server verified booking only'; END IF;
 IF p_expected_availability IS NULL OR p_expected_total IS NULL OR p_expected_total<=0 THEN RAISE EXCEPTION 'Confirm a valid round-trip quote first'; END IF;
 IF jsonb_typeof(p_stops) IS DISTINCT FROM 'array' OR jsonb_array_length(p_stops)>2 THEN RAISE EXCEPTION 'Maximum two outbound stops'; END IF;
 FOR v_stop IN SELECT value FROM jsonb_array_elements(p_stops) LOOP
  PERFORM public.resolve_round_trip_service_area((v_stop->>'latitude')::double precision,(v_stop->>'longitude')::double precision);
 END LOOP;
 v_quote:=public.quote_personal_round_trip_server(p_customer_id,p_vehicle_category,p_pickup,p_drop,p_departure,p_return_at,p_out_distance,p_return_distance,p_out_minutes,p_return_minutes,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng);
 IF (v_quote->>'availability_id')::uuid IS DISTINCT FROM p_expected_availability OR (v_quote->>'total_fare')::numeric IS DISTINCT FROM p_expected_total THEN RAISE EXCEPTION 'Round trip fare or vehicle changed; get a new quote'; END IF;
 v_locked_driver:=(v_quote->>'driver_id')::uuid;
 v_locked_vehicle:=(v_quote->>'vehicle_id')::uuid;
 PERFORM private.round_trip_lock(v_locked_driver,v_locked_vehicle);
 -- A competing publication or booking might have committed while the lock was awaited.
 -- Re-evaluate the entire reserved interval and identity, not only the outbound fare.
 v_quote:=public.quote_personal_round_trip_server(p_customer_id,p_vehicle_category,p_pickup,p_drop,p_departure,p_return_at,p_out_distance,p_return_distance,p_out_minutes,p_return_minutes,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng);
 IF (v_quote->>'driver_id')::uuid IS DISTINCT FROM v_locked_driver OR (v_quote->>'vehicle_id')::uuid IS DISTINCT FROM v_locked_vehicle OR
    (v_quote->>'availability_id')::uuid IS DISTINCT FROM p_expected_availability OR (v_quote->>'total_fare')::numeric IS DISTINCT FROM p_expected_total THEN
   RAISE EXCEPTION 'Round trip fare or vehicle changed; get a new quote';
 END IF;
 v_id:=public.create_taxi_booking_with_quote_server_multistop(p_customer_id,'outstation_personal',p_vehicle_category,p_pickup,p_drop,p_departure,p_out_distance,p_distance_source,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_stops);
 SELECT * INTO v_saved FROM public.bookings WHERE id=v_id FOR UPDATE;
 IF v_saved.fare_snapshot->>'availability_id' IS DISTINCT FROM v_quote->>'availability_id' OR v_saved.fare_quote IS DISTINCT FROM (v_quote->'round_trip'->>'outbound_fare')::numeric THEN RAISE EXCEPTION 'Outbound quote changed; get a new round trip quote'; END IF;
 UPDATE public.bookings SET fare_quote=(v_quote->>'total_fare')::numeric,fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)||v_quote WHERE id=v_id;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(v_id,p_customer_id,'round_trip_reserved',v_quote->'round_trip');
 RETURN jsonb_build_object('bookingId',v_id,'fareQuote',v_quote);
END $function$;

CREATE OR REPLACE FUNCTION private.publish_sharing_round_trip(p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop text, p_outbound_at timestamp with time zone, p_return_at timestamp with time zone, p_total_seats integer, p_outbound_distance numeric, p_return_distance numeric, p_outbound_minutes integer, p_return_minutes integer, p_pickup_lat double precision, p_pickup_lng double precision, p_drop_lat double precision, p_drop_lng double precision, p_pickup_place text, p_drop_place text, p_outbound_area uuid, p_return_area uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    AND rc_capacity_verified) THEN RAISE EXCEPTION 'Approved own vehicle required'; END IF;
  -- Serialize publication for this driver, including ordinary departures.
  PERFORM private.round_trip_lock(v_driver,p_vehicle_id);
  IF NOT EXISTS (SELECT 1 FROM public.vehicles
    WHERE id=p_vehicle_id AND driver_id=v_driver AND active AND verification_status='approved'
    AND rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required'; END IF;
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
END $function$;

CREATE OR REPLACE FUNCTION private.publish_verified_personal_route(p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop text, p_pickup_place text, p_drop_place text, p_pickup_lat double precision, p_pickup_lng double precision, p_drop_lat double precision, p_drop_lng double precision, p_departure timestamp with time zone, p_distance numeric, p_minutes integer, p_pickup_area uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_driver_id IS NULL THEN RAISE EXCEPTION 'Server verified driver required';END IF;
 PERFORM set_config('request.jwt.claim.sub',p_driver_id::text,true);
 IF auth.uid() IS DISTINCT FROM p_driver_id THEN RAISE EXCEPTION 'Driver identity mismatch';END IF;
 IF p_departure IS NULL OR p_departure<now()+interval '15 minutes' OR p_distance IS NULL OR p_distance<=0 OR p_distance>2000 OR p_minutes IS NULL OR p_minutes NOT BETWEEN 1 AND 2880 THEN RAISE EXCEPTION 'Invalid verified route distance or time';END IF;
 IF p_pickup_area IS NULL OR (public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng)->>'id')::uuid IS DISTINCT FROM p_pickup_area THEN RAISE EXCEPTION 'Verified pickup service area required';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 PERFORM private.round_trip_lock(p_driver_id,p_vehicle_id);
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 IF private.round_trip_conflicts(p_driver_id,p_vehicle_id,p_departure,p_departure+make_interval(mins=>p_minutes),NULL,NULL,NULL,true) THEN RAISE EXCEPTION 'Existing driver or vehicle reservation overlaps';END IF;
 RETURN public.driver_publish_personal_outstation_route(p_vehicle_id,p_pickup,p_drop,p_pickup_place,p_drop_place,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_departure,p_distance,p_minutes);
END $function$;

CREATE OR REPLACE FUNCTION private.publish_verified_sharing_one_way(p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop text, p_departure timestamp with time zone, p_total_seats integer, p_distance numeric, p_duration_minutes integer, p_pickup_lat double precision, p_pickup_lng double precision, p_drop_lat double precision, p_drop_lng double precision, p_pickup_place text, p_drop_place text, p_pickup_area uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_trip uuid;v_end timestamptz;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_driver_id IS NULL THEN RAISE EXCEPTION 'Server verified driver required';END IF;
 PERFORM set_config('request.jwt.claim.sub',p_driver_id::text,true);
 IF auth.uid() IS DISTINCT FROM p_driver_id THEN RAISE EXCEPTION 'Driver identity mismatch';END IF;
 IF p_departure IS NULL OR p_departure<now()+interval '2 hours' OR p_distance IS NULL OR p_distance<=0 OR p_distance>2000 OR p_duration_minutes IS NULL OR p_duration_minutes NOT BETWEEN 1 AND 2880 THEN RAISE EXCEPTION 'Invalid verified departure, distance or duration'; END IF;
 IF p_pickup_area IS NULL OR (public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng)->>'id')::uuid IS DISTINCT FROM p_pickup_area THEN RAISE EXCEPTION 'Verified pickup service area required';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 PERFORM private.round_trip_lock(p_driver_id,p_vehicle_id);
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 v_end:=p_departure+make_interval(mins=>p_duration_minutes);
 IF private.round_trip_conflicts(p_driver_id,p_vehicle_id,p_departure,v_end,NULL,NULL,NULL,true) THEN RAISE EXCEPTION 'Existing driver or vehicle reservation overlaps';END IF;
 PERFORM set_config('dsafar.verified_round_trip_end',v_end::text,true);
 v_trip:=public.create_sharing_trip_from_approved_seat_layout(p_vehicle_id,p_pickup,p_drop,p_departure,p_total_seats,p_distance,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_pickup_area);
 INSERT INTO private.sharing_verified_one_way_intervals VALUES(v_trip,p_duration_minutes);
 PERFORM set_config('dsafar.verified_round_trip_end','',true);
 RETURN v_trip;
END $function$;


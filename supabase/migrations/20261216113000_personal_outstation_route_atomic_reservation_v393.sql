-- v393: Atomically reserve a Personal Outstation route when its booking is created.
-- Also respect the Admin Outstation Taxi master switch when a Driver publishes a route.
DO $$
DECLARE v_def text;
DECLARE v_old text := '  INSERT INTO public.bookings(customer_id,booking_type,vehicle_category,pickup,drop_location,scheduled_at,status,fare_quote,fare_snapshot,';
DECLARE v_new text := $insert$
  IF p_booking_type='outstation_personal' THEN
    UPDATE public.driver_personal_outstation_routes
       SET active=false,updated_at=now()
     WHERE id=NULLIF(v_fare->>'availability_id','')::uuid AND active=true;
    IF NOT FOUND THEN RAISE EXCEPTION 'यह Driver Route अभी किसी दूसरी Booking में reserve हो चुका है। नया Fare Quote लें।'; END IF;
  END IF;
  INSERT INTO public.bookings(customer_id,booking_type,vehicle_category,pickup,drop_location,scheduled_at,status,fare_quote,fare_snapshot,
$insert$;
BEGIN
 SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure) INTO v_def;
 IF position('reserve हो चुका है' in v_def)=0 THEN
  v_def:=replace(v_def,v_old,v_new);
  IF position('reserve हो चुका है' in v_def)=0 THEN RAISE EXCEPTION 'Could not add atomic Personal route reservation'; END IF;
  EXECUTE v_def;
 END IF;
END $$;

CREATE OR REPLACE FUNCTION public.driver_publish_personal_outstation_route(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_pickup_place_id text, p_drop_place_id text,
  p_pickup_latitude double precision, p_pickup_longitude double precision, p_drop_latitude double precision, p_drop_longitude double precision,
  p_departure_at timestamptz, p_distance_km numeric, p_route_duration_minutes integer
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_driver uuid := auth.uid(); v_route_id uuid; v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
  IF v_driver IS NULL THEN RAISE EXCEPTION 'पहले Driver OTP Login करें'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.platform_service_settings WHERE service_key='outstation_taxi' AND enabled=true) THEN RAISE EXCEPTION 'Outstation Taxi सेवा अभी Admin द्वारा बंद है'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver AND dp.verification_status='approved' AND dp.online=true) THEN RAISE EXCEPTION 'Approved और Online Driver होना जरूरी है'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=v_driver AND v.active=true AND v.verification_status='approved' AND v.rc_capacity_verified=true AND v.rc_passenger_capacity>=2 AND lower(v.category) NOT IN ('bike','scooter','auto')) THEN RAISE EXCEPTION 'केवल Approved Car/Taxi और verified RC capacity वाला वाहन चुनें'; END IF;
  IF nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL OR nullif(trim(p_pickup_place_id),'') IS NULL OR nullif(trim(p_drop_place_id),'') IS NULL
    OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
    OR p_departure_at < now()+interval '15 minutes' OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000
    OR p_route_duration_minutes IS NULL OR p_route_duration_minutes<=0 OR p_route_duration_minutes>2880 THEN RAISE EXCEPTION 'Route, Google Places location, future departure और verified distance/time सही भरें'; END IF;
  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver FOR UPDATE;
  IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT (v_sub.status='active' AND v_sub.current_period_end>now())) THEN RAISE EXCEPTION 'Driver subscription active होना जरूरी है'; END IF;
  UPDATE public.driver_personal_outstation_routes SET active=false,updated_at=now() WHERE driver_id=v_driver AND vehicle_id=p_vehicle_id AND active=true AND departure_at BETWEEN p_departure_at-interval '90 minutes' AND p_departure_at+interval '90 minutes';
  INSERT INTO public.driver_personal_outstation_routes(driver_id,vehicle_id,pickup,drop_location,pickup_place_id,drop_place_id,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,departure_at,distance_km,route_duration_minutes)
  VALUES(v_driver,p_vehicle_id,trim(p_pickup),trim(p_drop_location),trim(p_pickup_place_id),trim(p_drop_place_id),p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_departure_at,p_distance_km,p_route_duration_minutes)
  RETURNING id INTO v_route_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver,'personal_outstation_route_published','driver_personal_outstation_routes',v_route_id,jsonb_build_object('vehicle_id',p_vehicle_id,'pickup',p_pickup,'drop_location',p_drop_location,'departure_at',p_departure_at));
  RETURN v_route_id;
END $$;

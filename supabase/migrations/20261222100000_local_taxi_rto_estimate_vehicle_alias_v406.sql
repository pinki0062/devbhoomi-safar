-- v406: Make Local Taxi estimates and dispatch category aliases agree.
-- Scooty/Bike/Auto retain their own Admin fare rows; Local Car uses Driver RTO class.

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure)
    INTO v_def;
  v_old := $old$
 ELSE
  v_fare_category := CASE
   WHEN v_category IN ('sedan','suv_muv','max_bolero','seven_seater') THEN 'car'
   ELSE trim(p_vehicle_category)
  END;
  v_fare := public.quote_taxi_fare(v_fare_category,v_area.area_type,p_distance_km,0,p_scheduled_at,0,0,0);
 END IF;
$old$;
  v_new := $new$
 ELSE
  IF v_category IN ('scooter','bike','auto') THEN
    v_fare := public.quote_taxi_fare(v_category,v_area.area_type,p_distance_km,0,p_scheduled_at,0,0,0);
  ELSE
    IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL THEN
      RAISE EXCEPTION 'Local Car booking के लिए Pickup GPS जरूरी है ताकि Driver RTO Fare Estimate निकले।';
    END IF;
    v_fare := public.customer_quote_nearest_driver_taxi_fare(
      p_pickup_latitude,p_pickup_longitude,p_pickup,
      CASE WHEN v_category='innova_crysta' THEN 'suv_muv' ELSE p_vehicle_category END,
      p_distance_km,'auto'
    );
  END IF;
 END IF;
$new$;
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local server quote block not found; v406 stopped safely'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- Customer preview uses the same RTO estimate RPC as the trusted booking writer.
-- Keep the existing generic quote RPC for Scooty/Bike/Auto and other callers.

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO v_def;
  v_def:=replace(v_def,
    'lower(v.category)=lower(v_booking.vehicle_category)',
    'lower(v.category)=CASE WHEN lower(v_booking.vehicle_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(v_booking.vehicle_category) END');
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) INTO v_def;
  v_def:=replace(v_def,
    'lower(v.category)=lower(new.vehicle_category)',
    'lower(v.category)=CASE WHEN lower(new.vehicle_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(new.vehicle_category) END');
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO v_def;
  v_def:=replace(v_def,
    'lower(v.category)=lower(b.vehicle_category)',
    'lower(v.category)=CASE WHEN lower(b.vehicle_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(b.vehicle_category) END');
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_def:=replace(v_def,
    'AND (v_category IS NULL OR lower(v.category)=lower(v_category))',
    'AND (v_category IS NULL OR lower(v.category)=CASE WHEN lower(v_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(v_category) END)');
  v_def:=replace(v_def,
    'IF v_booking_type=''local'' THEN' || chr(10) || '    v_fare_key := CASE v_rto_fare_category',
    'IF v_booking_type=''local'' AND lower(v_category) NOT IN (''scooter'',''bike'',''auto'') THEN' || chr(10) || '    v_fare_key := CASE v_rto_fare_category');
  IF position('lower(v_category) NOT IN (''scooter'',''bike'',''auto'')' in v_def)=0 THEN
    RAISE EXCEPTION 'Could not preserve two-wheeler/Auto fare rows while applying RTO fare re-quote';
  END IF;
  EXECUTE v_def;
END $$;

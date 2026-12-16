-- v388: block accepting taxi bookings that overlap an already assigned ride.
DO $$
DECLARE v_def text; nl text := chr(10);
BEGIN
 SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
 v_def := replace(v_def,
   '  v_quoted_vehicle_id uuid;'||nl||'  v_sub public.driver_subscriptions%ROWTYPE;',
   '  v_quoted_vehicle_id uuid;'||nl||
   '  v_booking_distance_km numeric;'||nl||
   '  v_conflict boolean := false;'||nl||
   '  v_sub public.driver_subscriptions%ROWTYPE;');
 v_def := replace(v_def,
   '         NULLIF(b.fare_snapshot->>''vehicle_id'','''')::uuid'||nl||
   '  INTO v_booking_type,v_category,v_pickup_locality,v_pickup_district,'||nl||
   '       v_scheduled_at,v_quoted_driver_id,v_quoted_vehicle_id',
   '         NULLIF(b.fare_snapshot->>''vehicle_id'','''')::uuid,'||nl||
   '         NULLIF(b.fare_snapshot->>''distance_km'','''')::numeric'||nl||
   '  INTO v_booking_type,v_category,v_pickup_locality,v_pickup_district,'||nl||
   '       v_scheduled_at,v_quoted_driver_id,v_quoted_vehicle_id,v_booking_distance_km');
 v_def := replace(v_def,
   '  IF v_scheduled_at<now()-interval ''5 minutes'' THEN RAISE EXCEPTION ''This ride has expired and can no longer be accepted''; END IF;',
   '  IF v_scheduled_at<now()-interval ''5 minutes'' THEN RAISE EXCEPTION ''This ride has expired and can no longer be accepted''; END IF;'||nl||nl||
   '  -- Prevent overlapping assigned rides; conservative duration estimate from verified route distance.'||nl||
   '  SELECT EXISTS ('||nl||
   '    SELECT 1 FROM public.bookings x'||nl||
   '    WHERE x.driver_id=v_driver_id AND x.id<>p_booking_id'||nl||
   '      AND x.status IN (''accepted'',''driver_arriving'',''ongoing'')'||nl||
   '      AND tstzrange(x.scheduled_at, x.scheduled_at + make_interval(hours => greatest(2, ceil(COALESCE(NULLIF(x.fare_snapshot->>''distance_km'','''')::numeric,35)/35)::integer + 1)), ''[)'')'||nl||
   '          && tstzrange(v_scheduled_at, v_scheduled_at + make_interval(hours => greatest(2, ceil(COALESCE(v_booking_distance_km,35)/35)::integer + 1)), ''[)'')'||nl||
   '  ) INTO v_conflict;'||nl||
   '  IF v_conflict THEN RAISE EXCEPTION ''आपकी दूसरी Taxi Booking का समय इस Ride से टकरा रहा है। पहले से Accepted Ride पूरी करें या दूसरी उपलब्ध तारीख चुनें।''; END IF;');
 IF position('v_booking_distance_km' in v_def)=0 OR position('v_conflict' in v_def)=0 THEN
   RAISE EXCEPTION 'Could not safely patch driver accept overlap guard';
 END IF;
 EXECUTE v_def;
END $$;

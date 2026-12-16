-- v386: Personal Outstation bookings are dispatched only to the exact
-- approved driver/vehicle used by the server-side fare quote. Local rides keep
-- the existing driver-selected Admin Service Area matching rules.

CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
BEGIN
  IF v_driver_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true
  ) THEN
    RAISE EXCEPTION 'केवल Approved और Online Driver ही Ride देख सकते हैं।';
  END IF;
  RETURN QUERY
  SELECT b.* FROM public.bookings b
  WHERE b.status='pending' AND b.driver_id IS NULL
    AND b.scheduled_at >= now()-interval '5 minutes'
    AND (
      (b.booking_type='outstation_personal'
       AND b.fare_snapshot->>'driver_id'=v_driver_id::text
       AND EXISTS (
         SELECT 1 FROM public.vehicles v
         WHERE v.id=(b.fare_snapshot->>'vehicle_id')::uuid AND v.driver_id=v_driver_id
           AND v.active=true AND v.verification_status='approved'
           AND lower(v.category)=lower(b.vehicle_category)
       ))
      OR
      (b.booking_type<>'outstation_personal'
       AND cardinality(COALESCE((SELECT dp.service_areas FROM public.driver_profiles dp WHERE dp.user_id=v_driver_id),ARRAY[]::uuid[]))>0
       AND EXISTS (
         SELECT 1 FROM public.vehicles v WHERE v.driver_id=v_driver_id
           AND v.active=true AND v.verification_status='approved'
           AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category))
       )
       AND EXISTS (
         SELECT 1 FROM public.driver_profiles dp
         CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id)
         JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
         WHERE dp.user_id=v_driver_id
           AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR assigned.area_id=ANY(dp.admin_service_areas))
           AND lower(COALESCE(b.fare_snapshot->>'pickup_locality',''))=lower(sa.locality)
           AND (NULLIF(b.fare_snapshot->>'district','') IS NULL OR lower(b.fare_snapshot->>'district')=lower(sa.district))
       ))
    )
  ORDER BY b.scheduled_at ASC LIMIT 100;
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_booking_type text;
  v_category text;
  v_pickup_locality text;
  v_pickup_district text;
  v_scheduled_at timestamptz;
  v_vehicle_id uuid;
  v_quoted_driver_id uuid;
  v_quoted_vehicle_id uuid;
  v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true) THEN
    RAISE EXCEPTION 'Approved online driver required';
  END IF;

  SELECT b.booking_type,b.vehicle_category,b.fare_snapshot->>'pickup_locality',
    b.fare_snapshot->>'district',b.scheduled_at,
    NULLIF(b.fare_snapshot->>'driver_id','')::uuid,
    NULLIF(b.fare_snapshot->>'vehicle_id','')::uuid
  INTO v_booking_type,v_category,v_pickup_locality,v_pickup_district,
    v_scheduled_at,v_quoted_driver_id,v_quoted_vehicle_id
  FROM public.bookings b
  WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
  IF v_scheduled_at<now()-interval '5 minutes' THEN RAISE EXCEPTION 'This ride has expired and can no longer be accepted'; END IF;

  IF v_booking_type='outstation_personal' THEN
    IF v_quoted_driver_id IS DISTINCT FROM v_driver_id OR v_quoted_vehicle_id IS NULL THEN
      RAISE EXCEPTION 'यह Personal Outstation Booking उस Driver के लिए नहीं है जिसका Fare Quote बना था।';
    END IF;
    SELECT v.id INTO v_vehicle_id FROM public.vehicles v
    WHERE v.id=v_quoted_vehicle_id AND v.driver_id=v_driver_id AND v.active=true
      AND v.verification_status='approved' AND lower(v.category)=lower(v_category)
    FOR UPDATE;
    IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'Quoted vehicle अब Approved/Active नहीं है; Customer को नया Fare Quote लेना होगा।'; END IF;
  ELSE
    IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver_id
      AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0
      AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
        OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)) THEN
      RAISE EXCEPTION 'Approved online driver with saved and authorized service areas is required';
    END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id)
      JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
      WHERE dp.user_id=v_driver_id
        AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR assigned.area_id=ANY(dp.admin_service_areas))
        AND lower(COALESCE(v_pickup_locality,''))=lower(sa.locality)
        AND (NULLIF(v_pickup_district,'') IS NULL OR lower(v_pickup_district)=lower(sa.district))
    ) THEN RAISE EXCEPTION 'यह Local Taxi Booking आपके चुने हुए जिले और Service Area में नहीं है।'; END IF;
    SELECT v.id INTO v_vehicle_id FROM public.vehicles v
    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
      AND (v_category IS NULL OR lower(v.category)=lower(v_category))
    ORDER BY v.created_at ASC LIMIT 1;
    IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
  END IF;

  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Subscription record missing. Admin must activate the Driver trial or Driver must purchase a plan.'; END IF;
  IF v_sub.exempt_by_admin IS DISTINCT FROM true
    AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now())
    AND NOT (v_sub.status='active' AND v_sub.current_period_end>now()) THEN
    RAISE EXCEPTION 'Subscription expired or inactive. Renew to accept new rides.';
  END IF;

  UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
  WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
  VALUES(p_booking_id,v_driver_id,'accepted',jsonb_build_object('vehicle_id',v_vehicle_id,
    'booking_type',v_booking_type,'pickup_locality',v_pickup_locality,
    'pickup_district',v_pickup_district,'fare_quote_driver_locked',v_booking_type='outstation_personal'));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object(
    'vehicle_id',v_vehicle_id,'booking_type',v_booking_type,
    'pickup_area_checked',v_booking_type<>'outstation_personal',
    'fare_quote_driver_locked',v_booking_type='outstation_personal'));
  RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_list_open_taxi_bookings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_open_taxi_bookings() TO authenticated;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;

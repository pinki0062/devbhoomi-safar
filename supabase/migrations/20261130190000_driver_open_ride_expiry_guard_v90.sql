-- Hide expired pending taxi rides from drivers and reject stale acceptance attempts.
CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=auth.uid()
      AND dp.verification_status='approved'
      AND dp.online=true
      AND cardinality(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END)>0
  ) THEN
    RAISE EXCEPTION 'Only approved online drivers with assigned service areas can view open rides';
  END IF;
  RETURN QUERY
  SELECT b.* FROM public.bookings b
  WHERE b.status='pending' AND b.driver_id IS NULL
    AND b.scheduled_at >= now() - interval '5 minutes'
    AND EXISTS (
      SELECT 1 FROM public.vehicles v
      WHERE v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved'
        AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category))
    )
    AND EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      CROSS JOIN LATERAL unnest(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END) AS assigned(area_id)
      JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
      WHERE dp.user_id=auth.uid()
        AND (lower(coalesce(b.fare_snapshot->>'pickup_locality',''))=lower(sa.locality)
          OR (coalesce(b.fare_snapshot->>'pickup_locality','')='' AND lower(coalesce(b.pickup,'')) LIKE '%'||lower(sa.locality)||'%'))
    )
  ORDER BY b.scheduled_at ASC LIMIT 100;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_list_open_taxi_bookings() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_list_open_taxi_bookings() TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_driver_id uuid:=auth.uid(); v_category text; v_pickup text;
  v_pickup_locality text; v_scheduled_at timestamptz; v_vehicle_id uuid;
BEGIN
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true
      AND cardinality(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END)>0
  ) THEN RAISE EXCEPTION 'Approved online driver with an assigned service area is required'; END IF;
  SELECT b.vehicle_category,b.pickup,b.fare_snapshot->>'pickup_locality',b.scheduled_at
  INTO v_category,v_pickup,v_pickup_locality,v_scheduled_at
  FROM public.bookings b WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
  IF v_scheduled_at < now() - interval '5 minutes' THEN RAISE EXCEPTION 'This ride has expired and can no longer be accepted'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    CROSS JOIN LATERAL unnest(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END) AS assigned(area_id)
    JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
    WHERE dp.user_id=v_driver_id
      AND ((nullif(v_pickup_locality,'') IS NOT NULL AND lower(v_pickup_locality)=lower(sa.locality))
        OR (nullif(v_pickup_locality,'') IS NULL AND lower(coalesce(v_pickup,'')) LIKE '%'||lower(sa.locality)||'%'))
  ) THEN RAISE EXCEPTION 'यह बुकिंग आपके निर्धारित Service Area में नहीं है।'; END IF;
  SELECT v.id INTO v_vehicle_id FROM public.vehicles v
  WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
    AND (v_category IS NULL OR lower(v.category)=lower(v_category))
  ORDER BY v.created_at ASC LIMIT 1;
  IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
  UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
  WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
  VALUES(p_booking_id,v_driver_id,'accepted',jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_locality',v_pickup_locality));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,
    jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true,'pickup_locality',v_pickup_locality));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;

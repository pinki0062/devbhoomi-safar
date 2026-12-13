-- v348: Admin can quote and assign a parcel to an approved active sharing trip.
-- Driver access remains limited by driver_list_trip_parcels and parcel-otp.
CREATE OR REPLACE FUNCTION public.admin_list_parcel_assignment_trips()
RETURNS TABLE(
  id uuid, pickup text, drop_location text, departure_at timestamptz,
  driver_id uuid, vehicle_id uuid, vehicle_registration text
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management';
  END IF;
  RETURN QUERY
  SELECT st.id, st.pickup, st.drop_location, st.departure_at,
         st.driver_id, st.vehicle_id, v.registration_number
  FROM public.shared_taxi_trips st
  JOIN public.driver_profiles dp ON dp.user_id=st.driver_id AND dp.verification_status='approved'
  JOIN public.vehicles v ON v.id=st.vehicle_id AND v.active=true AND v.verification_status='approved'
  WHERE st.status IN ('scheduled','started')
    AND st.departure_at >= now() - interval '12 hours'
  ORDER BY st.departure_at LIMIT 200;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_assign_parcel_trip(p_booking_id uuid,p_trip_id uuid)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_booking public.parcel_bookings; v_trip public.shared_taxi_trips;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management';
  END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  IF v_booking.status <> 'quoted' OR coalesce(v_booking.quoted_price,0) <= 0 THEN
    RAISE EXCEPTION 'Parcel must be quoted before assigning a trip';
  END IF;
  SELECT * INTO v_trip FROM public.shared_taxi_trips WHERE id=p_trip_id;
  IF NOT FOUND OR v_trip.status NOT IN ('scheduled','started') THEN
    RAISE EXCEPTION 'Eligible scheduled trip not found';
  END IF;
  IF v_trip.departure_at < now() - interval '12 hours' THEN
    RAISE EXCEPTION 'Trip departure window has expired';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_trip.driver_id AND verification_status='approved') THEN
    RAISE EXCEPTION 'Assigned driver is not approved';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_trip.vehicle_id AND active=true AND verification_status='approved') THEN
    RAISE EXCEPTION 'Trip vehicle is not approved and active';
  END IF;
  UPDATE public.parcel_bookings SET shared_trip_id=p_trip_id,status='accepted'
  WHERE id=p_booking_id RETURNING * INTO v_booking;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'admin_assign_parcel_trip','parcel_booking',p_booking_id,
    jsonb_build_object('trip_id',p_trip_id,'driver_id',v_trip.driver_id,'quoted_price',v_booking.quoted_price));
  RETURN v_booking;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_parcel_assignment_trips() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_assign_parcel_trip(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_parcel_assignment_trips() TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.admin_assign_parcel_trip(uuid,uuid) TO authenticated,service_role;

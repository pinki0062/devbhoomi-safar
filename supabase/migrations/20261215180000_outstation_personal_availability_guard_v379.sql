-- v379: Hide Personal departures when their driver or vehicle is no longer eligible.
-- Re-check eligibility at search time and again when the driver responds to a request.

CREATE OR REPLACE FUNCTION public.customer_list_outstation_personal_trips(
  p_pickup text, p_drop_location text, p_departure_date date
) RETURNS TABLE(
  trip_id uuid, driver_id uuid, vehicle_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, total_fare numeric,
  vehicle_category text, vehicle_model text, vehicle_registration text
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR p_departure_date IS NULL THEN
    RAISE EXCEPTION 'Pickup and departure date are required';
  END IF;
  RETURN QUERY
  SELECT t.id,t.driver_id,t.vehicle_id,t.pickup,t.drop_location,t.departure_at,
         t.distance_km,t.total_fare,v.category,v.model,v.registration_number
  FROM public.outstation_personal_trips t
  JOIN public.vehicles v ON v.id=t.vehicle_id
  JOIN public.driver_profiles d ON d.user_id=t.driver_id
  WHERE t.status='scheduled'
    AND t.departure_at >= p_departure_date::timestamptz
    AND t.departure_at < (p_departure_date + 1)::timestamptz
    AND lower(t.pickup) LIKE '%'||lower(trim(p_pickup))||'%'
    AND (NULLIF(trim(p_drop_location),'') IS NULL
         OR lower(t.drop_location) LIKE '%'||lower(trim(p_drop_location))||'%')
    AND d.verification_status='approved' AND d.online=true
    AND v.active=true AND v.verification_status='approved'
  ORDER BY t.departure_at ASC;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_list_pending_outstation_personal_requests()
RETURNS TABLE(
  booking_id uuid, trip_id uuid, customer_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, fare_snapshot numeric,
  vehicle_category text, vehicle_model text, vehicle_registration text
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  RETURN QUERY
  SELECT b.id,b.trip_id,b.customer_id,t.pickup,t.drop_location,t.departure_at,
         t.distance_km,b.fare_snapshot,v.category,v.model,v.registration_number
  FROM public.outstation_personal_bookings b
  JOIN public.outstation_personal_trips t ON t.id=b.trip_id
  JOIN public.vehicles v ON v.id=t.vehicle_id
  JOIN public.driver_profiles d ON d.user_id=t.driver_id
  WHERE b.driver_id=auth.uid() AND b.status='pending' AND t.status='pending'
    AND d.verification_status='approved' AND d.online=true
    AND v.active=true AND v.verification_status='approved'
  ORDER BY t.departure_at ASC;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_list_pending_outstation_personal_requests() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_pending_outstation_personal_requests() TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_review_outstation_personal_request(
  p_booking_id uuid, p_accept boolean
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_booking public.outstation_personal_bookings%ROWTYPE;
  v_trip public.outstation_personal_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true
  ) THEN RAISE EXCEPTION 'केवल Approved और Online Driver ही Request पर निर्णय ले सकता है।'; END IF;

  SELECT * INTO v_booking
  FROM public.outstation_personal_bookings
  WHERE id=p_booking_id AND driver_id=auth.uid() AND status='pending'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending request नहीं मिली।'; END IF;

  SELECT * INTO v_trip FROM public.outstation_personal_trips
  WHERE id=v_booking.trip_id FOR UPDATE;
  IF NOT FOUND OR v_trip.status <> 'pending' THEN
    RAISE EXCEPTION 'यह Departure अब उपलब्ध नहीं है।';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id=v_trip.vehicle_id AND v.driver_id=auth.uid()
      AND v.active=true AND v.verification_status='approved'
  ) THEN RAISE EXCEPTION 'इस Trip का Approved Active वाहन उपलब्ध नहीं है।'; END IF;

  UPDATE public.outstation_personal_bookings
    SET status=CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END, updated_at=now()
    WHERE id=v_booking.id;
  UPDATE public.outstation_personal_trips
    SET status=CASE WHEN p_accept THEN 'booked' ELSE 'scheduled' END, updated_at=now()
    WHERE id=v_trip.id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),
    CASE WHEN p_accept THEN 'outstation_personal_request_accepted' ELSE 'outstation_personal_request_rejected' END,
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'customer_id',v_booking.customer_id));
  RETURN v_booking.id;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) TO authenticated;

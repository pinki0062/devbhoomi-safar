-- v378: Complete the request lifecycle for driver-published Outstation Personal trips.
-- A request reserves the single-vehicle departure while pending; only driver acceptance
-- changes the trip to booked. Rejection releases it back to scheduled.
ALTER TABLE public.outstation_personal_trips
  DROP CONSTRAINT IF EXISTS outstation_personal_trips_status_check;
ALTER TABLE public.outstation_personal_trips
  ADD CONSTRAINT outstation_personal_trips_status_check
  CHECK (status IN ('scheduled','pending','booked','cancelled','completed'));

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
         t.distance_km,b.fare_snapshot,v.category,v.vehicle_model,v.registration_number
  FROM public.outstation_personal_bookings b
  JOIN public.outstation_personal_trips t ON t.id=b.trip_id
  JOIN public.vehicles v ON v.id=t.vehicle_id
  WHERE b.driver_id=auth.uid() AND b.status='pending' AND t.status='pending'
  ORDER BY t.departure_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.driver_review_outstation_personal_request(
  p_booking_id uuid, p_accept boolean
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_booking public.outstation_personal_bookings%ROWTYPE;
        v_trip public.outstation_personal_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT * INTO v_booking FROM public.outstation_personal_bookings
   WHERE id=p_booking_id AND driver_id=auth.uid() AND status='pending'
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending request नहीं मिली।'; END IF;
  SELECT * INTO v_trip FROM public.outstation_personal_trips
   WHERE id=v_booking.trip_id FOR UPDATE;
  IF NOT FOUND OR v_trip.status <> 'pending' THEN RAISE EXCEPTION 'यह Departure अब उपलब्ध नहीं है।'; END IF;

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

CREATE OR REPLACE FUNCTION public.customer_list_my_outstation_personal_bookings()
RETURNS TABLE(
  booking_id uuid, trip_id uuid, driver_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, fare numeric, booking_status text,
  trip_status text, vehicle_category text, vehicle_model text, vehicle_registration text
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  RETURN QUERY
  SELECT b.id,t.id,t.driver_id,t.pickup,t.drop_location,t.departure_at,t.distance_km,
         b.fare_snapshot,b.status,t.status,v.category,v.vehicle_model,v.registration_number
  FROM public.outstation_personal_bookings b
  JOIN public.outstation_personal_trips t ON t.id=b.trip_id
  JOIN public.vehicles v ON v.id=t.vehicle_id
  WHERE b.customer_id=auth.uid()
  ORDER BY b.created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.driver_list_my_outstation_personal_history()
RETURNS TABLE(
  booking_id uuid, trip_id uuid, customer_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, fare numeric, booking_status text,
  trip_status text, vehicle_category text, vehicle_model text, vehicle_registration text
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  RETURN QUERY
  SELECT b.id,t.id,b.customer_id,t.pickup,t.drop_location,t.departure_at,t.distance_km,
         b.fare_snapshot,b.status,t.status,v.category,v.vehicle_model,v.registration_number
  FROM public.outstation_personal_bookings b
  JOIN public.outstation_personal_trips t ON t.id=b.trip_id
  JOIN public.vehicles v ON v.id=t.vehicle_id
  WHERE b.driver_id=auth.uid()
  ORDER BY b.created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.customer_book_outstation_personal_trip(p_trip_id uuid)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_trip public.outstation_personal_trips%ROWTYPE; v_booking uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT * INTO v_trip FROM public.outstation_personal_trips
   WHERE id=p_trip_id AND status='scheduled' AND departure_at > now()
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'यह Outstation Personal गाड़ी अब उपलब्ध नहीं है।'; END IF;
  IF v_trip.driver_id=auth.uid() THEN RAISE EXCEPTION 'Driver अपनी ही Trip बुक नहीं कर सकता'; END IF;
  INSERT INTO public.outstation_personal_bookings(trip_id,customer_id,driver_id,fare_snapshot)
   VALUES(v_trip.id,auth.uid(),v_trip.driver_id,v_trip.total_fare)
   RETURNING id INTO v_booking;
  UPDATE public.outstation_personal_trips SET status='pending',updated_at=now() WHERE id=v_trip.id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
   VALUES(auth.uid(),'outstation_personal_trip_booking_requested','outstation_personal_booking',v_booking,
     jsonb_build_object('trip_id',v_trip.id,'driver_id',v_trip.driver_id,'fare',v_trip.total_fare));
  RETURN v_booking;
END;
$$;

REVOKE ALL ON FUNCTION public.driver_list_pending_outstation_personal_requests() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.customer_list_my_outstation_personal_bookings() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.driver_list_my_outstation_personal_history() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.customer_book_outstation_personal_trip(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_pending_outstation_personal_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.customer_list_my_outstation_personal_bookings() TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_list_my_outstation_personal_history() TO authenticated;
GRANT EXECUTE ON FUNCTION public.customer_book_outstation_personal_trip(uuid) TO authenticated;

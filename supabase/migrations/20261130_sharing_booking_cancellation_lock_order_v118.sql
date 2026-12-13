CREATE OR REPLACE FUNCTION public.cancel_sharing_booking(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_trip_id uuid; v_seats integer; v_departure timestamptz; v_trip_status text;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_booking_id IS NULL THEN RAISE EXCEPTION 'Booking ID is required'; END IF;
 -- Consistent lock order: trip first, then booking, avoiding deadlocks with driver trip cancellation.
 SELECT b.trip_id INTO v_trip_id FROM public.shared_taxi_bookings b
 WHERE b.id=p_booking_id AND b.customer_id=auth.uid();
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking not found'; END IF;
 SELECT t.departure_at,t.status INTO v_departure,v_trip_status
 FROM public.shared_taxi_trips t WHERE t.id=v_trip_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Sharing Trip not found'; END IF;
 IF v_trip_status<>'scheduled' OR v_departure<=now() THEN RAISE EXCEPTION 'Trip has started, departed, or was cancelled'; END IF;
 SELECT b.seats_booked INTO v_seats FROM public.shared_taxi_bookings b
 WHERE b.id=p_booking_id AND b.customer_id=auth.uid() AND b.status='confirmed' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is already cancelled or not active'; END IF;
 UPDATE public.shared_taxi_bookings SET status='cancelled'
 WHERE id=p_booking_id AND customer_id=auth.uid() AND status='confirmed';
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is already cancelled or not active'; END IF;
 UPDATE public.shared_taxi_trips SET available_seats=LEAST(total_seats,available_seats+v_seats)
 WHERE id=v_trip_id AND status='scheduled';
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'sharing_booking_cancelled','shared_taxi_booking',p_booking_id,
  jsonb_build_object('trip_id',v_trip_id,'seats_released',v_seats,'cancelled_at',now()));
 RETURN true;
END; $function$;

CREATE OR REPLACE FUNCTION public.driver_update_sharing_trip_status(p_trip_id uuid,p_new_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_status text; v_departure timestamptz; v_driver_status text;
 v_cancelled_bookings integer:=0; v_cancelled_seats integer:=0;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_trip_id IS NULL OR p_new_status NOT IN ('started','completed','cancelled') THEN RAISE EXCEPTION 'Invalid trip or status'; END IF;
 SELECT d.verification_status INTO v_driver_status FROM public.driver_profiles d WHERE d.user_id=auth.uid();
 IF v_driver_status IS DISTINCT FROM 'approved' THEN RAISE EXCEPTION 'Only approved drivers can manage trips'; END IF;
 SELECT t.status,t.departure_at INTO v_status,v_departure FROM public.shared_taxi_trips t
 WHERE t.id=p_trip_id AND t.driver_id=auth.uid() FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Trip not found'; END IF;
 IF p_new_status='started' AND v_status='scheduled' THEN
  UPDATE public.shared_taxi_trips SET status='started' WHERE id=p_trip_id;
 ELSIF p_new_status='completed' AND v_status='started' THEN
  UPDATE public.shared_taxi_trips SET status='completed' WHERE id=p_trip_id;
 ELSIF p_new_status='cancelled' AND v_status='scheduled' AND v_departure>now() THEN
  -- Trip status notification trigger runs before confirmed bookings are marked cancelled.
  UPDATE public.shared_taxi_trips SET status='cancelled',available_seats=total_seats WHERE id=p_trip_id;
  SELECT count(*),coalesce(sum(seats_booked),0)::integer INTO v_cancelled_bookings,v_cancelled_seats
  FROM public.shared_taxi_bookings WHERE trip_id=p_trip_id AND status='confirmed';
  UPDATE public.shared_taxi_bookings SET status='cancelled' WHERE trip_id=p_trip_id AND status='confirmed';
 ELSE RAISE EXCEPTION 'Invalid status transition'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'sharing_trip_status_changed','shared_taxi_trip',p_trip_id,
  jsonb_build_object('from',v_status,'to',p_new_status,'cancelled_bookings',v_cancelled_bookings,
   'cancelled_seats',v_cancelled_seats,'changed_at',now()));
 RETURN true;
END; $function$;

REVOKE ALL ON FUNCTION public.cancel_sharing_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.cancel_sharing_booking(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_update_sharing_trip_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_update_sharing_trip_status(uuid,text) TO authenticated;

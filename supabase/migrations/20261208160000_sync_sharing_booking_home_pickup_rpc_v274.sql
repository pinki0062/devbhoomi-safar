-- Reconcile source migration history with the already-deployed Home Pickup-aware RPC.
-- This is an idempotent CREATE OR REPLACE; do not apply unrelated draft seat-layout migrations.
CREATE OR REPLACE FUNCTION public.book_sharing_seats(
  p_trip_id uuid,
  p_seats integer,
  p_pickup_option text DEFAULT 'self'::text,
  p_home_pickup_address text DEFAULT NULL::text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_trip public.shared_taxi_trips%ROWTYPE;
  v_booking_id uuid;
  v_estimated_amount numeric;
  v_option text := lower(trim(coalesce(p_pickup_option,'self')));
  v_address text := nullif(trim(p_home_pickup_address),'');
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_seats IS NULL OR p_seats<=0 OR p_seats>12 THEN RAISE EXCEPTION 'Select 1 to 12 seats'; END IF;
  IF v_option NOT IN('self','home') THEN RAISE EXCEPTION 'Pickup option must be self or home'; END IF;
  IF v_option='home' AND v_address IS NULL THEN RAISE EXCEPTION 'Home Pickup address is required'; END IF;
  IF v_option='home' AND length(v_address)>300 THEN RAISE EXCEPTION 'Home Pickup address is too long'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=auth.uid()) THEN RAISE EXCEPTION 'Customer profile not found'; END IF;
  PERFORM public.finalize_due_sharing_trip_fares(p_trip_id);
  SELECT t.* INTO v_trip FROM public.shared_taxi_trips t
  JOIN public.driver_profiles dp ON dp.user_id=t.driver_id
  JOIN public.vehicles v ON v.id=t.vehicle_id AND v.driver_id=t.driver_id
  JOIN public.service_areas sa ON sa.id=t.pickup_service_area_id
  WHERE t.id=p_trip_id AND t.driver_id<>auth.uid() AND t.status='scheduled'
    AND t.fare_locked_at IS NULL AND t.fare_cutoff_at>now() AND t.departure_at>now()
    AND t.available_seats>=p_seats AND t.pickup_service_area_id IS NOT NULL AND sa.active=true
    AND dp.verification_status='approved' AND dp.online=true
    AND t.pickup_service_area_id=ANY(COALESCE(dp.service_areas,ARRAY[]::uuid[]))
    AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR t.pickup_service_area_id=ANY(dp.admin_service_areas))
    AND v.active=true AND v.verification_status='approved'
  FOR UPDATE OF t;
  IF NOT FOUND THEN RAISE EXCEPTION 'यह Sharing Trip उपलब्ध नहीं है। Fare cutoff, Driver approval, Service Area, वाहन, समय या सीटों की उपलब्धता बदल गई हो सकती है।'; END IF;
  IF v_option='home' AND v_trip.departure_at<now()+interval '2 hours' THEN
    RAISE EXCEPTION 'Home Pickup कम-से-कम 2 घंटे पहले चुनना जरूरी है।';
  END IF;
  UPDATE public.shared_taxi_trips SET available_seats=available_seats-p_seats
  WHERE id=v_trip.id AND status='scheduled' AND fare_locked_at IS NULL AND available_seats>=p_seats
  RETURNING * INTO v_trip;
  IF NOT FOUND THEN RAISE EXCEPTION 'चुनी हुई सीटें अभी उपलब्ध नहीं हैं। Refresh करें।'; END IF;
  v_estimated_amount:=ROUND(v_trip.total_route_fare/v_trip.total_seats,2)*p_seats;
  INSERT INTO public.shared_taxi_bookings(
    trip_id,customer_id,seats_booked,amount,status,pickup_option,home_pickup_address,
    home_pickup_advance,advance_payment_status,advance_refund_status,advance_refund_due
  ) VALUES(
    v_trip.id,auth.uid(),p_seats,v_estimated_amount,'pending',v_option,
    CASE WHEN v_option='home' THEN v_address ELSE NULL END,
    CASE WHEN v_option='home' THEN 100 ELSE 0 END,
    CASE WHEN v_option='home' THEN 'pending' ELSE 'not_required' END,
    'not_applicable',0
  ) RETURNING id INTO v_booking_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_seats_requested','shared_taxi_booking',v_booking_id,
    jsonb_build_object('trip_id',v_trip.id,'seats',p_seats,'pickup_option',v_option,
      'home_pickup_advance',CASE WHEN v_option='home' THEN 100 ELSE 0 END,
      'total_route_fare',v_trip.total_route_fare,'fare_cutoff_at',v_trip.fare_cutoff_at,
      'available_seats_after_request',v_trip.available_seats));
  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id)
  VALUES(v_trip.driver_id,'New sharing seat request | नई सीट बुकिंग रिक्वेस्ट',
    'A customer requested '||p_seats||' seat(s). Accept or reject before departure cutoff. | ग्राहक ने '||p_seats||' सीट की रिक्वेस्ट भेजी है।',
    'shared_taxi_booking',v_booking_id);
  RETURN v_booking_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.book_sharing_seats(uuid,integer,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seats(uuid,integer,text,text) TO authenticated;

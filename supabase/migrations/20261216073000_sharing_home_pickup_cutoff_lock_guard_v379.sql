-- Serialize Home Pickup decisions and advance confirmation with trip departure/cutoff.
-- Always lock trip before booking, matching cancellation and driver trip-status lock order.
CREATE OR REPLACE FUNCTION public.driver_decide_sharing_home_pickup(p_booking_id uuid, p_accept boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_customer uuid;
  v_trip_id uuid;
  v_trip public.shared_taxi_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;

  SELECT b.trip_id INTO v_trip_id
  FROM public.shared_taxi_bookings b
  JOIN public.shared_taxi_trips t ON t.id=b.trip_id
  WHERE b.id=p_booking_id AND t.driver_id=auth.uid();
  IF NOT FOUND THEN RAISE EXCEPTION 'Home Pickup booking not found'; END IF;

  SELECT * INTO v_trip
  FROM public.shared_taxi_trips
  WHERE id=v_trip_id
  FOR UPDATE;

  IF v_trip.status <> 'scheduled'
     OR v_trip.departure_at <= now()
     OR v_trip.fare_cutoff_at <= now()
     OR v_trip.fare_locked_at IS NOT NULL
     OR v_trip.driver_departed_at IS NOT NULL
     OR v_trip.driver_arrived_at IS NOT NULL THEN
    RAISE EXCEPTION 'Home Pickup decision cutoff has passed';
  END IF;

  SELECT b.customer_id INTO v_customer
  FROM public.shared_taxi_bookings b
  WHERE b.id=p_booking_id AND b.trip_id=v_trip_id
    AND b.status='confirmed' AND b.pickup_option='home'
    AND b.home_pickup_status='pending'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending Home Pickup request not found'; END IF;

  IF p_accept THEN
    UPDATE public.shared_taxi_bookings
    SET home_pickup_status='accepted'
    WHERE id=p_booking_id AND home_pickup_status='pending';

    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id)
    VALUES(v_customer,'Home Pickup accepted | घर से लेने की मंजूरी',
      'Driver accepted your Home Pickup request. ₹100 advance will be adjusted in the trip total. | ड्राइवर घर से लेने के लिए तैयार है। ₹100 एडवांस कुल किराये में एडजस्ट होगा।',
      'shared_taxi_booking',p_booking_id);
  ELSE
    UPDATE public.shared_taxi_bookings
    SET home_pickup_status='rejected',pickup_option='self',home_pickup_address=NULL,
        home_pickup_advance=0,advance_payment_status='not_required',
        home_pickup_distance_km=0,home_pickup_charge=0,
        advance_refund_status='not_applicable',advance_refund_due=0
    WHERE id=p_booking_id AND home_pickup_status='pending';

    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id)
    VALUES(v_customer,'Home Pickup declined | घर से Pickup अस्वीकार',
      'Driver declined Home Pickup. Your seat booking remains confirmed; please reach the regular Pickup Point. No Home Pickup advance or distance charge applies. | सीट बुकिंग पक्की है; कृपया सामान्य Pickup Point पर आएँ। Home Pickup का एडवांस या दूरी चार्ज नहीं लगेगा।',
      'shared_taxi_booking',p_booking_id);
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),CASE WHEN p_accept THEN 'sharing_home_pickup_accepted' ELSE 'sharing_home_pickup_rejected' END,
    'shared_taxi_booking',p_booking_id,jsonb_build_object('trip_id',v_trip_id,'customer_id',v_customer));
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_confirm_sharing_home_pickup_advance(p_booking_id uuid, p_payment_mode text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_customer uuid;
  v_trip_id uuid;
  v_trip public.shared_taxi_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_payment_mode NOT IN('cash','upi_manual') THEN RAISE EXCEPTION 'Unsupported advance payment mode'; END IF;

  SELECT b.trip_id INTO v_trip_id
  FROM public.shared_taxi_bookings b
  JOIN public.shared_taxi_trips t ON t.id=b.trip_id
  WHERE b.id=p_booking_id AND t.driver_id=auth.uid();
  IF NOT FOUND THEN RAISE EXCEPTION 'Home Pickup booking not found'; END IF;

  SELECT * INTO v_trip
  FROM public.shared_taxi_trips
  WHERE id=v_trip_id
  FOR UPDATE;

  IF v_trip.status <> 'scheduled'
     OR v_trip.departure_at <= now()
     OR v_trip.fare_cutoff_at <= now()
     OR v_trip.fare_locked_at IS NOT NULL
     OR v_trip.driver_departed_at IS NOT NULL
     OR v_trip.driver_arrived_at IS NOT NULL THEN
    RAISE EXCEPTION 'Home Pickup advance confirmation cutoff has passed';
  END IF;

  UPDATE public.shared_taxi_bookings b
  SET advance_payment_status=CASE WHEN p_payment_mode='cash' THEN 'paid_cash' ELSE 'paid_upi' END
  WHERE b.id=p_booking_id AND b.trip_id=v_trip_id
    AND b.pickup_option='home' AND b.home_pickup_status='accepted'
    AND b.home_pickup_advance=100 AND b.status='confirmed'
    AND b.advance_payment_status='pending'
  RETURNING b.customer_id INTO v_customer;

  IF v_customer IS NULL THEN
    RAISE EXCEPTION 'Confirmed and accepted Home Pickup booking with pending advance not found';
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_home_pickup_advance_collected','shared_taxi_booking',p_booking_id,
    jsonb_build_object('payment_mode',p_payment_mode,'amount',100,'trip_id',v_trip_id));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id)
  VALUES(v_customer,'Home Pickup advance received | ₹100 एडवांस प्राप्त',
    'Driver confirmed receipt of your ₹100 Home Pickup advance. | ड्राइवर ने आपका ₹100 Home Pickup एडवांस प्राप्त होना दर्ज किया।',
    'shared_taxi_booking',p_booking_id);

  RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_decide_sharing_home_pickup(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_decide_sharing_home_pickup(uuid, boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_confirm_sharing_home_pickup_advance(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_confirm_sharing_home_pickup_advance(uuid, text) TO authenticated;

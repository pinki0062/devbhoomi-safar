-- Avoid duplicate customer cancellation notifications by notifying only rows
-- transitioned by this emergency-cancellation transaction.
CREATE OR REPLACE FUNCTION public.driver_cancel_sharing_trip_emergency(p_trip_id uuid, p_emergency_reason text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_status text;
  v_departure timestamptz;
  v_total_amount numeric(12,2):=0;
  v_penalty numeric(12,2):=0;
  v_confirmed_bookings integer:=0;
  v_confirmed_seats integer:=0;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF nullif(trim(p_emergency_reason),'') IS NULL OR length(trim(p_emergency_reason))<8 THEN
    RAISE EXCEPTION 'Emergency cancellation reason (at least 8 characters) is required';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved') THEN
    RAISE EXCEPTION 'Only approved drivers can cancel their Sharing Trip';
  END IF;

  SELECT t.status,t.departure_at INTO v_status,v_departure
  FROM public.shared_taxi_trips t
  WHERE t.id=p_trip_id AND t.driver_id=auth.uid()
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Trip not found'; END IF;
  IF v_status<>'scheduled' OR v_departure<=now() THEN
    RAISE EXCEPTION 'Only a future scheduled trip can be emergency-cancelled';
  END IF;

  SELECT coalesce(sum(b.amount),0),count(*)::integer,coalesce(sum(b.seats_booked),0)::integer
  INTO v_total_amount,v_confirmed_bookings,v_confirmed_seats
  FROM public.shared_taxi_bookings b
  WHERE b.trip_id=p_trip_id AND b.status='confirmed';

  v_penalty:=round(v_total_amount*0.70,2);

  INSERT INTO public.partner_security_accounts(user_id,partner_type,security_balance,penalty_outstanding)
  VALUES(auth.uid(),'driver',0,0) ON CONFLICT(user_id,partner_type) DO NOTHING;
  UPDATE public.partner_security_accounts
  SET penalty_outstanding=penalty_outstanding+v_penalty,updated_at=now()
  WHERE user_id=auth.uid() AND partner_type='driver';

  UPDATE public.shared_taxi_trips
  SET status='cancelled',available_seats=total_seats,
      driver_cancellation_reason=trim(p_emergency_reason),
      driver_cancellation_penalty=v_penalty,
      driver_penalty_outstanding=v_penalty,
      driver_cancelled_at=now()
  WHERE id=p_trip_id;

  IF v_penalty>0 THEN
    INSERT INTO public.partner_financial_ledger(
      user_id,partner_type,entry_type,amount,reference_type,reference_id,
      description,metadata,created_by
    )
    VALUES(
      auth.uid(),'driver','driver_cancellation_penalty_payout_due',v_penalty,
      'shared_taxi_trip',p_trip_id,
      '70% emergency cancellation penalty to be recovered from future driver payout or settlement',
      jsonb_build_object('total_confirmed_booking_amount',v_total_amount,
        'penalty_percent',70,'penalty_total',v_penalty,'security_debit',0,
        'reason',trim(p_emergency_reason)),auth.uid()
    );
  END IF;

  WITH cancelled_bookings AS (
    UPDATE public.shared_taxi_bookings
    SET status='cancelled',
        home_pickup_status=CASE WHEN pickup_option='home' THEN 'cancelled' ELSE home_pickup_status END,
        advance_refund_status=CASE
          WHEN home_pickup_advance>0 AND advance_payment_status IN('paid_cash','paid_upi') THEN 'eligible'
          ELSE 'not_applicable' END,
        advance_refund_due=CASE
          WHEN home_pickup_advance>0 AND advance_payment_status IN('paid_cash','paid_upi') THEN home_pickup_advance
          ELSE 0 END
    WHERE trip_id=p_trip_id AND status IN('pending','confirmed')
    RETURNING id,customer_id,home_pickup_advance,advance_payment_status,
              advance_refund_status,advance_refund_due
  )
  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  SELECT cb.customer_id,
    'Sharing trip cancelled by driver | ड्राइवर ने शेयरिंग ट्रिप रद्द की',
    CASE
      WHEN cb.home_pickup_advance>0 AND cb.advance_payment_status IN('paid_cash','paid_upi')
      THEN 'Driver cancelled this trip for an emergency. Your collected Home Pickup advance of ₹'
        ||cb.home_pickup_advance::text||' is marked refund-eligible; support will process the return. | ड्राइवर की आपात स्थिति के कारण ट्रिप रद्द हुई। आपका ₹'
        ||cb.home_pickup_advance::text||' एडवांस Refund के लिए दर्ज किया गया है।'
      ELSE 'Driver cancelled this Sharing trip for an emergency. Please book another trip. | ड्राइवर की आपात स्थिति के कारण शेयरिंग ट्रिप रद्द हुई। कृपया दूसरी ट्रिप बुक करें।'
    END,
    'shared_taxi_booking',cb.id,
    jsonb_build_object('trip_id',p_trip_id,
      'advance_refund_status',cb.advance_refund_status,
      'advance_refund_due',cb.advance_refund_due)
  FROM cancelled_bookings cb;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_emergency_sharing_trip_cancelled','shared_taxi_trip',p_trip_id,
    jsonb_build_object('reason',trim(p_emergency_reason),
      'confirmed_booking_amount',v_total_amount,'penalty_percent',70,
      'penalty_total',v_penalty,'security_debit',0,'payout_deduction_due',v_penalty,
      'cancelled_bookings',v_confirmed_bookings,'cancelled_seats',v_confirmed_seats));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(auth.uid(),'Emergency cancellation penalty applied | आपातकालीन रद्द शुल्क',
    'Trip रद्द हुई। Confirmed Booking ₹'||v_total_amount::text||' का 70% Penalty ₹'||v_penalty::text||
    ' है। यह राशि अगली Payout / Settlement से adjust होगी।',
    'shared_taxi_trip',p_trip_id,
    jsonb_build_object('penalty',v_penalty,'security_debit',0,'payout_due',v_penalty));

  RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.driver_cancel_sharing_trip_emergency(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_cancel_sharing_trip_emergency(uuid, text) TO authenticated;

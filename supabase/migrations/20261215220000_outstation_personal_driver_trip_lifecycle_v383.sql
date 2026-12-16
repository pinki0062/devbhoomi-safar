-- v383: Driver start/complete and emergency cancellation for accepted Personal Outstation bookings.
-- Reuses the existing 70% emergency cancellation penalty rule for an accepted whole-car fare.
ALTER TABLE public.outstation_personal_trips
  ADD COLUMN IF NOT EXISTS started_at timestamptz,
  ADD COLUMN IF NOT EXISTS completed_at timestamptz,
  ADD COLUMN IF NOT EXISTS driver_cancellation_reason text,
  ADD COLUMN IF NOT EXISTS driver_cancellation_penalty numeric(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS driver_penalty_outstanding numeric(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS driver_cancelled_at timestamptz;

ALTER TABLE public.outstation_personal_trips
  DROP CONSTRAINT IF EXISTS outstation_personal_trips_status_check;
ALTER TABLE public.outstation_personal_trips
  ADD CONSTRAINT outstation_personal_trips_status_check
  CHECK (status IN ('scheduled','pending','booked','started','cancelled','completed'));

CREATE OR REPLACE FUNCTION public.driver_update_outstation_personal_trip_status(
  p_booking_id uuid, p_new_status text
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_booking public.outstation_personal_bookings%ROWTYPE;
  v_trip public.outstation_personal_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_new_status NOT IN ('started','completed') THEN
    RAISE EXCEPTION 'केवल Start या Complete स्थिति यहाँ बदली जा सकती है।';
  END IF;

  SELECT * INTO v_booking
  FROM public.outstation_personal_bookings
  WHERE id=p_booking_id AND driver_id=auth.uid() AND status='accepted'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Accepted Personal Booking नहीं मिली।'; END IF;

  SELECT * INTO v_trip FROM public.outstation_personal_trips
  WHERE id=v_booking.trip_id AND driver_id=auth.uid()
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Personal Departure नहीं मिली।'; END IF;

  IF p_new_status='started' AND v_trip.status='booked' THEN
    UPDATE public.outstation_personal_trips
    SET status='started',started_at=now(),updated_at=now()
    WHERE id=v_trip.id;
  ELSIF p_new_status='completed' AND v_trip.status='started' THEN
    UPDATE public.outstation_personal_trips
    SET status='completed',completed_at=now(),updated_at=now()
    WHERE id=v_trip.id;
    UPDATE public.outstation_personal_bookings
    SET status='completed',updated_at=now()
    WHERE id=v_booking.id AND status='accepted';
  ELSE
    RAISE EXCEPTION 'गलत Trip Status: Start केवल Confirmed Trip पर और Complete केवल Started Trip पर होगा।';
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'outstation_personal_trip_status_changed',
    'outstation_personal_trip',v_trip.id,
    jsonb_build_object('booking_id',v_booking.id,'from',v_trip.status,'to',p_new_status,'changed_at',now()));

  IF p_new_status='completed' THEN
    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
    VALUES(v_booking.customer_id,'Outstation Personal Trip Completed | यात्रा पूरी हुई',
      'आपकी Outstation Personal यात्रा पूरी हो गई है।',
      'outstation_personal_booking',v_booking.id,
      jsonb_build_object('trip_id',v_trip.id,'status','completed'));
  ELSE
    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
    VALUES(v_booking.customer_id,'Outstation Personal Trip Started | यात्रा शुरू हुई',
      'Driver ने आपकी Outstation Personal यात्रा शुरू कर दी है।',
      'outstation_personal_booking',v_booking.id,
      jsonb_build_object('trip_id',v_trip.id,'status','started'));
  END IF;
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.driver_cancel_outstation_personal_trip_emergency(
  p_booking_id uuid, p_emergency_reason text
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_booking public.outstation_personal_bookings%ROWTYPE;
  v_trip public.outstation_personal_trips%ROWTYPE;
  v_penalty numeric(12,2);
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_emergency_reason),'') IS NULL OR length(trim(p_emergency_reason))<8 THEN
    RAISE EXCEPTION 'Emergency reason कम से कम 8 अक्षरों का होना चाहिए।';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id=auth.uid() AND d.verification_status='approved'
  ) THEN RAISE EXCEPTION 'केवल Approved Driver Emergency Cancellation कर सकता है।'; END IF;

  SELECT * INTO v_booking
  FROM public.outstation_personal_bookings
  WHERE id=p_booking_id AND driver_id=auth.uid() AND status='accepted'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active Accepted Personal Booking नहीं मिली।'; END IF;

  SELECT * INTO v_trip
  FROM public.outstation_personal_trips
  WHERE id=v_booking.trip_id AND driver_id=auth.uid()
  FOR UPDATE;
  IF NOT FOUND OR v_trip.status<>'booked' OR v_trip.departure_at<=now() THEN
    RAISE EXCEPTION 'केवल भविष्य की Confirmed और अभी शुरू न हुई Trip Emergency में रद्द हो सकती है।';
  END IF;

  v_penalty:=round(v_booking.fare_snapshot*0.70,2);

  INSERT INTO public.partner_security_accounts(user_id,partner_type,security_balance,penalty_outstanding)
  VALUES(auth.uid(),'driver',0,0)
  ON CONFLICT(user_id,partner_type) DO NOTHING;
  UPDATE public.partner_security_accounts
  SET penalty_outstanding=penalty_outstanding+v_penalty,updated_at=now()
  WHERE user_id=auth.uid() AND partner_type='driver';

  UPDATE public.outstation_personal_bookings
  SET status='cancelled',updated_at=now()
  WHERE id=v_booking.id AND status='accepted';
  UPDATE public.outstation_personal_trips
  SET status='cancelled',driver_cancellation_reason=trim(p_emergency_reason),
      driver_cancellation_penalty=v_penalty,driver_penalty_outstanding=v_penalty,
      driver_cancelled_at=now(),updated_at=now()
  WHERE id=v_trip.id;

  IF v_penalty>0 THEN
    INSERT INTO public.partner_financial_ledger(
      user_id,partner_type,entry_type,amount,reference_type,reference_id,
      description,metadata,created_by
    ) VALUES(
      auth.uid(),'driver','driver_cancellation_penalty_payout_due',v_penalty,
      'outstation_personal_trip',v_trip.id,
      '70% emergency cancellation penalty to be recovered from future driver payout or settlement',
      jsonb_build_object('fare',v_booking.fare_snapshot,'penalty_percent',70,
        'penalty_total',v_penalty,'reason',trim(p_emergency_reason)),auth.uid()
    );
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_emergency_outstation_personal_trip_cancelled',
    'outstation_personal_trip',v_trip.id,
    jsonb_build_object('booking_id',v_booking.id,'reason',trim(p_emergency_reason),
      'fare',v_booking.fare_snapshot,'penalty_percent',70,'penalty_total',v_penalty));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_booking.customer_id,'Outstation Personal Trip Cancelled | यात्रा रद्द',
    'Driver ने Emergency के कारण आपकी Outstation Personal यात्रा रद्द की है। सहायता के लिए Support से संपर्क करें।',
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'status','cancelled','reason',trim(p_emergency_reason)));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(auth.uid(),'Emergency cancellation penalty applied | आपातकालीन रद्द शुल्क',
    'Personal Trip रद्द हुई। Fare ₹'||v_booking.fare_snapshot::text||
    ' का 70% Penalty ₹'||v_penalty::text||' अगली Payout / Settlement से adjust होगी।',
    'outstation_personal_trip',v_trip.id,
    jsonb_build_object('penalty',v_penalty,'payout_due',v_penalty));

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.driver_update_outstation_personal_trip_status(uuid,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.driver_cancel_outstation_personal_trip_emergency(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_update_outstation_personal_trip_status(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_cancel_outstation_personal_trip_emergency(uuid,text) TO authenticated;


-- Include emergency cancellation accounting in the driver's Personal trip history.
DROP FUNCTION IF EXISTS public.driver_list_my_outstation_personal_history();
CREATE FUNCTION public.driver_list_my_outstation_personal_history()
RETURNS TABLE(
  booking_id uuid, trip_id uuid, customer_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, fare numeric, booking_status text,
  trip_status text, vehicle_category text, vehicle_model text, vehicle_registration text,
  driver_cancellation_reason text, driver_cancellation_penalty numeric,
  driver_penalty_outstanding numeric
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  RETURN QUERY
  SELECT b.id,t.id,b.customer_id,t.pickup,t.drop_location,t.departure_at,t.distance_km,
         b.fare_snapshot,b.status,t.status,v.category,v.model,v.registration_number,
         t.driver_cancellation_reason,t.driver_cancellation_penalty,t.driver_penalty_outstanding
  FROM public.outstation_personal_bookings b
  JOIN public.outstation_personal_trips t ON t.id=b.trip_id
  JOIN public.vehicles v ON v.id=t.vehicle_id
  WHERE b.driver_id=auth.uid()
  ORDER BY b.created_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_list_my_outstation_personal_history() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_outstation_personal_history() TO authenticated;

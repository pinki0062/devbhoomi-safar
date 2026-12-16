-- v382: Let a customer withdraw a Personal Outstation request before driver acceptance.
-- Accepted bookings are deliberately excluded; no refund or driver-penalty policy is inferred here.
CREATE OR REPLACE FUNCTION public.customer_cancel_outstation_personal_booking(
  p_booking_id uuid
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_booking public.outstation_personal_bookings%ROWTYPE;
  v_trip public.outstation_personal_trips%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;

  SELECT * INTO v_booking
  FROM public.outstation_personal_bookings
  WHERE id=p_booking_id AND customer_id=auth.uid()
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Personal Outstation Booking नहीं मिली।'; END IF;
  IF v_booking.status <> 'pending' THEN
    RAISE EXCEPTION 'Driver के Accept करने के बाद या पहले ही रद्द हुई Booking को यहाँ से रद्द नहीं किया जा सकता।';
  END IF;

  SELECT * INTO v_trip
  FROM public.outstation_personal_trips
  WHERE id=v_booking.trip_id
  FOR UPDATE;
  IF NOT FOUND OR v_trip.status <> 'pending' THEN
    RAISE EXCEPTION 'यह Pending Departure अब रद्द करने योग्य नहीं है।';
  END IF;

  UPDATE public.outstation_personal_bookings
  SET status='cancelled', updated_at=now()
  WHERE id=v_booking.id AND status='pending';
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking की स्थिति बदल चुकी है; Refresh करके देखें।'; END IF;

  UPDATE public.outstation_personal_trips
  SET status='scheduled', updated_at=now()
  WHERE id=v_trip.id AND status='pending';

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'customer_cancelled_outstation_personal_request',
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'driver_id',v_booking.driver_id,
      'previous_booking_status','pending','departure_reopened',true));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_booking.driver_id,'Personal Outstation Request Withdrawn | अनुरोध वापस लिया',
    'Customer ने Pending Outstation Personal Booking रद्द कर दी है। Departure फिर से उपलब्ध है।',
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'status','cancelled'));

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.customer_cancel_outstation_personal_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_cancel_outstation_personal_booking(uuid) TO authenticated;

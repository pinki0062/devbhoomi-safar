-- v384: Prevent accepting expired Personal departures and notify both parties.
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

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_trip.driver_id,'New Personal Outstation Request | नई बुकिंग रिक्वेस्ट',
    'Customer ने आपकी Outstation Personal Departure के लिए Booking Request भेजी है।',
    'outstation_personal_booking',v_booking,
    jsonb_build_object('trip_id',v_trip.id,'customer_id',auth.uid(),'status','pending'));
  RETURN v_booking;
END;
$$;

CREATE OR REPLACE FUNCTION public.driver_review_outstation_personal_request(
  p_booking_id uuid, p_accept boolean
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_booking public.outstation_personal_bookings%ROWTYPE;
  v_trip public.outstation_personal_trips%ROWTYPE;
  v_online boolean;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_accept IS NULL THEN RAISE EXCEPTION 'Accept या Reject का निर्णय चुनें।'; END IF;
  SELECT d.online INTO v_online FROM public.driver_profiles d
  WHERE d.user_id=auth.uid() AND d.verification_status='approved';
  IF NOT FOUND THEN RAISE EXCEPTION 'केवल Approved Driver ही Request पर निर्णय ले सकता है।'; END IF;
  IF p_accept AND COALESCE(v_online,false)=false THEN
    RAISE EXCEPTION 'Request Accept करने के लिए Driver का Online होना जरूरी है।';
  END IF;

  SELECT * INTO v_booking FROM public.outstation_personal_bookings
  WHERE id=p_booking_id AND driver_id=auth.uid() AND status='pending'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pending request नहीं मिली।'; END IF;

  SELECT * INTO v_trip FROM public.outstation_personal_trips
  WHERE id=v_booking.trip_id FOR UPDATE;
  IF NOT FOUND OR v_trip.status <> 'pending' THEN
    RAISE EXCEPTION 'यह Departure अब उपलब्ध नहीं है।';
  END IF;

  IF p_accept AND v_trip.departure_at <= now() THEN
    RAISE EXCEPTION 'Departure का समय निकल चुका है। इस Request को Accept नहीं किया जा सकता।';
  END IF;
  IF p_accept AND NOT EXISTS (
    SELECT 1 FROM public.vehicles v
    WHERE v.id=v_trip.vehicle_id AND v.driver_id=auth.uid()
      AND v.active=true AND v.verification_status='approved'
  ) THEN RAISE EXCEPTION 'Accept करने के लिए Approved Active वाहन उपलब्ध होना चाहिए।'; END IF;

  UPDATE public.outstation_personal_bookings
  SET status=CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,updated_at=now()
  WHERE id=v_booking.id;
  UPDATE public.outstation_personal_trips
  SET status=CASE WHEN p_accept THEN 'booked' ELSE 'scheduled' END,updated_at=now()
  WHERE id=v_trip.id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),
    CASE WHEN p_accept THEN 'outstation_personal_request_accepted' ELSE 'outstation_personal_request_rejected' END,
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'customer_id',v_booking.customer_id,
      'driver_online',COALESCE(v_online,false),'departure_at',v_trip.departure_at));

  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_booking.customer_id,
    CASE WHEN p_accept THEN 'Personal Outstation Booking Confirmed | बुकिंग कन्फर्म'
         ELSE 'Personal Outstation Request Declined | अनुरोध अस्वीकार' END,
    CASE WHEN p_accept THEN 'Driver ने आपकी Outstation Personal Booking स्वीकार कर ली है।'
         ELSE 'Driver ने आपकी Outstation Personal Request स्वीकार नहीं की। Departure फिर से उपलब्ध है।' END,
    'outstation_personal_booking',v_booking.id,
    jsonb_build_object('trip_id',v_trip.id,'booking_status',CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END));
  RETURN v_booking.id;
END;
$$;

REVOKE ALL ON FUNCTION public.customer_book_outstation_personal_trip(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_book_outstation_personal_trip(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_review_outstation_personal_request(uuid,boolean) TO authenticated;

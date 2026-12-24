-- Staging: app-generated taxi and hotel codes only; no SMS or paid provider.
CREATE OR REPLACE FUNCTION public.service_generate_taxi_ride_otp(p_booking_id uuid,p_customer_id uuid,p_otp_hash text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE b public.bookings%ROWTYPE; ts timestamptz:=clock_timestamp(); saved uuid;
BEGIN
  IF p_customer_id IS NULL OR p_otp_hash IS NULL OR p_otp_hash !~ '^[0-9a-f]{64}$' THEN RETURN 'invalid_request'; END IF;
  SELECT * INTO b FROM public.bookings WHERE id=p_booking_id;
  IF NOT FOUND THEN RETURN 'booking_not_found'; END IF;
  IF b.customer_id IS DISTINCT FROM p_customer_id THEN RETURN 'forbidden'; END IF;
  IF b.driver_id IS NULL OR b.status NOT IN ('accepted','driver_arriving') THEN RETURN 'invalid_status'; END IF;
  INSERT INTO public.taxi_ride_start_otps AS o
    (booking_id,customer_id,driver_id,otp_hash,expires_at,attempts,last_sent_at,created_at)
    VALUES(b.id,b.customer_id,b.driver_id,p_otp_hash,ts+interval '5 minutes',0,ts,ts)
  ON CONFLICT(booking_id) DO UPDATE SET customer_id=excluded.customer_id,driver_id=excluded.driver_id,
    otp_hash=excluded.otp_hash,expires_at=excluded.expires_at,attempts=0,last_sent_at=excluded.last_sent_at,created_at=excluded.created_at
    WHERE o.verified_at IS NULL AND o.last_sent_at<=ts-interval '60 seconds'
  RETURNING booking_id INTO saved;
  IF saved IS NULL THEN
    IF EXISTS(SELECT 1 FROM public.taxi_ride_start_otps WHERE booking_id=p_booking_id AND verified_at IS NOT NULL) THEN RETURN 'already_used'; END IF;
    RETURN 'cooldown';
  END IF;
  RETURN 'generated';
END $$;
CREATE OR REPLACE FUNCTION public.service_generate_hotel_checkin_otp(p_booking_group_id uuid,p_customer_id uuid,p_otp_hash text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE g public.hotel_booking_groups%ROWTYPE; owner uuid; ts timestamptz:=clock_timestamp(); saved uuid;
BEGIN
  IF p_customer_id IS NULL OR p_otp_hash IS NULL OR p_otp_hash !~ '^[0-9a-f]{64}$' THEN RETURN 'invalid_request'; END IF;
  SELECT * INTO g FROM public.hotel_booking_groups WHERE id=p_booking_group_id FOR UPDATE;
  IF NOT FOUND THEN RETURN 'booking_not_found'; END IF;
  IF g.customer_id IS DISTINCT FROM p_customer_id THEN RETURN 'forbidden'; END IF;
  IF g.booking_status<>'confirmed' OR g.check_in<>(ts AT TIME ZONE 'Asia/Kolkata')::date THEN RETURN 'invalid_status'; END IF;
  SELECT owner_id INTO owner FROM public.hotels WHERE id=g.hotel_id;
  IF owner IS NULL THEN RETURN 'invalid_status'; END IF;
  INSERT INTO public.hotel_checkin_otp_challenges AS o
    (booking_group_id,customer_id,hotel_owner_id,otp_hash,expires_at,attempts,last_generated_at,created_at)
    VALUES(g.id,g.customer_id,owner,p_otp_hash,ts+interval '5 minutes',0,ts,ts)
  ON CONFLICT(booking_group_id) DO UPDATE SET customer_id=excluded.customer_id,hotel_owner_id=excluded.hotel_owner_id,
    otp_hash=excluded.otp_hash,expires_at=excluded.expires_at,attempts=0,last_generated_at=excluded.last_generated_at,created_at=excluded.created_at
    WHERE o.verified_at IS NULL AND o.last_generated_at<=ts-interval '60 seconds'
  RETURNING booking_group_id INTO saved;
  IF saved IS NULL THEN
    IF EXISTS(SELECT 1 FROM public.hotel_checkin_otp_challenges WHERE booking_group_id=p_booking_group_id AND verified_at IS NOT NULL) THEN RETURN 'already_used'; END IF;
    RETURN 'cooldown';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
    VALUES(p_customer_id,'hotel_checkin_otp_generated','hotel_booking_group',g.id,'{}'::jsonb);
  RETURN 'generated';
END $$;
REVOKE ALL ON FUNCTION public.service_generate_taxi_ride_otp(uuid,uuid,text), public.service_generate_hotel_checkin_otp(uuid,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.service_generate_taxi_ride_otp(uuid,uuid,text), public.service_generate_hotel_checkin_otp(uuid,uuid,text) TO service_role;

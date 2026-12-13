CREATE OR REPLACE FUNCTION public.driver_verify_taxi_ride_start_otp_atomic(
  p_booking_id uuid,
  p_otp_hash text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_driver uuid := auth.uid();
  v_otp public.taxi_ride_start_otps%ROWTYPE;
  v_booking public.bookings%ROWTYPE;
BEGIN
  IF v_driver IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'code', 'login_required');
  END IF;
  IF p_booking_id IS NULL OR p_otp_hash IS NULL OR length(p_otp_hash) <> 64 THEN
    RETURN jsonb_build_object('ok', false, 'code', 'invalid_request');
  END IF;
  SELECT * INTO v_otp FROM public.taxi_ride_start_otps WHERE booking_id = p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'code', 'otp_not_found'); END IF;
  IF v_otp.driver_id <> v_driver THEN RETURN jsonb_build_object('ok', false, 'code', 'forbidden'); END IF;
  IF v_otp.verified_at IS NOT NULL THEN RETURN jsonb_build_object('ok', false, 'code', 'otp_already_used'); END IF;
  IF v_otp.expires_at <= now() THEN RETURN jsonb_build_object('ok', false, 'code', 'otp_expired'); END IF;
  IF v_otp.attempts >= 5 THEN RETURN jsonb_build_object('ok', false, 'code', 'attempt_limit'); END IF;
  IF v_otp.otp_hash <> p_otp_hash THEN
    UPDATE public.taxi_ride_start_otps SET attempts = attempts + 1 WHERE booking_id = p_booking_id;
    RETURN jsonb_build_object('ok', false, 'code', 'incorrect_otp', 'attempts_remaining', greatest(0, 4 - v_otp.attempts));
  END IF;
  SELECT * INTO v_booking FROM public.bookings WHERE id = p_booking_id AND driver_id = v_driver FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'code', 'assigned_booking_not_found'); END IF;
  IF v_booking.status NOT IN ('accepted', 'driver_arriving') THEN
    RETURN jsonb_build_object('ok', false, 'code', 'invalid_ride_status');
  END IF;
  IF v_booking.status = 'accepted' THEN PERFORM public.driver_update_taxi_booking_status(p_booking_id, 'driver_arriving'); END IF;
  PERFORM public.driver_update_taxi_booking_status(p_booking_id, 'ongoing');
  UPDATE public.taxi_ride_start_otps SET verified_at = now() WHERE booking_id = p_booking_id AND verified_at IS NULL;
  RETURN jsonb_build_object('ok', true, 'ride_status', 'ongoing');
END;
$$;
REVOKE ALL ON FUNCTION public.driver_verify_taxi_ride_start_otp_atomic(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_verify_taxi_ride_start_otp_atomic(uuid, text) TO authenticated, service_role;

CREATE TABLE IF NOT EXISTS public.parcel_otp_challenges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parcel_booking_id uuid NOT NULL REFERENCES public.parcel_bookings(id) ON DELETE CASCADE,
  challenge_type text NOT NULL CHECK (challenge_type IN ('pickup','delivery')),
  driver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  otp_hash text NOT NULL CHECK (length(otp_hash)=64),
  expires_at timestamptz NOT NULL,
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 5),
  last_sent_at timestamptz NOT NULL DEFAULT now(),
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(parcel_booking_id, challenge_type)
);
ALTER TABLE public.parcel_otp_challenges ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.parcel_otp_challenges FROM anon, authenticated;
GRANT ALL ON public.parcel_otp_challenges TO service_role;

CREATE OR REPLACE FUNCTION public.driver_list_trip_parcels()
RETURNS SETOF public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public, private, pg_temp AS $$
DECLARE v_driver uuid:=auth.uid();
BEGIN
 IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver AND dp.verification_status='approved') THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;
 RETURN QUERY SELECT pb.* FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id JOIN public.vehicles v ON v.id=st.vehicle_id
 WHERE st.driver_id=v_driver AND st.status IN ('scheduled','published','active') AND v.active=true AND v.verification_status='approved' AND pb.status IN ('accepted','picked_up','in_transit') ORDER BY st.departure_at,pb.created_at;
END; $$;
REVOKE ALL ON FUNCTION public.driver_list_trip_parcels() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_trip_parcels() TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_set_parcel_in_transit(p_booking_id uuid)
RETURNS public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public, private, pg_temp AS $$
DECLARE v_driver uuid:=auth.uid(); v_row public.parcel_bookings;
BEGIN
 IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 SELECT pb.* INTO v_row FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id WHERE pb.id=p_booking_id AND st.driver_id=v_driver FOR UPDATE OF pb;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned parcel not found'; END IF;
 IF v_row.status<>'picked_up' THEN RAISE EXCEPTION 'Parcel must be picked up before transit'; END IF;
 UPDATE public.parcel_bookings SET status='in_transit' WHERE id=p_booking_id RETURNING * INTO v_row;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver,'driver_parcel_in_transit','parcel_booking',p_booking_id,jsonb_build_object('status','in_transit'));
 RETURN v_row;
END; $$;
REVOKE ALL ON FUNCTION public.driver_set_parcel_in_transit(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_parcel_in_transit(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_verify_parcel_otp(p_booking_id uuid,p_challenge_type text,p_otp_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_driver uuid:=auth.uid(); v_ch public.parcel_otp_challenges%ROWTYPE; v_row public.parcel_bookings%ROWTYPE;
BEGIN
 IF v_driver IS NULL THEN RETURN jsonb_build_object('ok',false,'code','login_required'); END IF;
 IF p_challenge_type NOT IN ('pickup','delivery') OR p_otp_hash IS NULL OR length(p_otp_hash)<>64 THEN RETURN jsonb_build_object('ok',false,'code','invalid_request'); END IF;
 SELECT * INTO v_ch FROM public.parcel_otp_challenges WHERE parcel_booking_id=p_booking_id AND challenge_type=p_challenge_type FOR UPDATE;
 IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','otp_not_found'); END IF;
 IF v_ch.driver_id<>v_driver THEN RETURN jsonb_build_object('ok',false,'code','forbidden'); END IF;
 IF v_ch.verified_at IS NOT NULL THEN RETURN jsonb_build_object('ok',false,'code','otp_already_used'); END IF;
 IF v_ch.expires_at<=now() THEN RETURN jsonb_build_object('ok',false,'code','otp_expired'); END IF;
 IF v_ch.attempts>=5 THEN RETURN jsonb_build_object('ok',false,'code','attempt_limit'); END IF;
 IF v_ch.otp_hash<>p_otp_hash THEN UPDATE public.parcel_otp_challenges SET attempts=attempts+1 WHERE id=v_ch.id; RETURN jsonb_build_object('ok',false,'code','incorrect_otp','attempts_remaining',greatest(0,4-v_ch.attempts)); END IF;
 SELECT pb.* INTO v_row FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id WHERE pb.id=p_booking_id AND st.driver_id=v_driver FOR UPDATE OF pb;
 IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','assigned_parcel_not_found'); END IF;
 IF p_challenge_type='pickup' AND v_row.status='accepted' THEN UPDATE public.parcel_bookings SET status='picked_up' WHERE id=p_booking_id;
 ELSIF p_challenge_type='delivery' AND v_row.status='in_transit' THEN RETURN jsonb_build_object('ok',false,'code','delivery_proof_required');
 ELSE RETURN jsonb_build_object('ok',false,'code','invalid_parcel_status'); END IF;
 UPDATE public.parcel_otp_challenges SET verified_at=now() WHERE id=v_ch.id AND verified_at IS NULL;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver,'parcel_'||p_challenge_type||'_otp_verified','parcel_booking',p_booking_id,jsonb_build_object('verified',true));
 RETURN jsonb_build_object('ok',true,'parcel_status','picked_up');
END; $$;
REVOKE ALL ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text) TO authenticated,service_role;

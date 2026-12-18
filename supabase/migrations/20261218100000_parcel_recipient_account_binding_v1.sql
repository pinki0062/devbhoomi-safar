-- Parcel recipient account binding foundation.
-- Draft branch migration only; do not apply to production until full OTP flow QA.
ALTER TABLE public.parcel_bookings
  ADD COLUMN IF NOT EXISTS sender_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS receiver_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS receiver_accepted_at timestamptz;

CREATE INDEX IF NOT EXISTS parcel_bookings_sender_user_idx
  ON public.parcel_bookings(sender_user_id) WHERE sender_user_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS parcel_bookings_receiver_user_idx
  ON public.parcel_bookings(receiver_user_id) WHERE receiver_user_id IS NOT NULL;

CREATE OR REPLACE FUNCTION private.parcel_phone_last10(p_phone text)
RETURNS text LANGUAGE sql IMMUTABLE PARALLEL SAFE
SET search_path=pg_catalog AS $$
  SELECT CASE WHEN length(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g')) >= 10
    THEN right(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g'),10) ELSE NULL END;
$$;

CREATE OR REPLACE FUNCTION public.parcel_bind_sender_account()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_phone text;
BEGIN
  IF auth.uid() IS NULL OR NEW.customer_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Sender must be the signed-in booking customer';
  END IF;
  SELECT phone INTO v_phone FROM auth.users
   WHERE id=auth.uid() AND phone_confirmed_at IS NOT NULL;
  IF v_phone IS NULL OR private.parcel_phone_last10(v_phone)
       IS DISTINCT FROM private.parcel_phone_last10(NEW.parcel_details->>'sender_phone') THEN
    RAISE EXCEPTION 'Sender mobile must match the verified login mobile';
  END IF;
  NEW.sender_user_id := auth.uid();
  NEW.receiver_user_id := NULL;
  NEW.receiver_accepted_at := NULL;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS parcel_bind_sender_account_before_insert ON public.parcel_bookings;
CREATE TRIGGER parcel_bind_sender_account_before_insert
BEFORE INSERT ON public.parcel_bookings
FOR EACH ROW EXECUTE FUNCTION public.parcel_bind_sender_account();

CREATE OR REPLACE FUNCTION public.parcel_accept_recipient_invitation(p_booking_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_user uuid:=auth.uid(); v_phone text; v_booking public.parcel_bookings%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT phone INTO v_phone FROM auth.users
   WHERE id=v_user AND phone_confirmed_at IS NOT NULL;
  IF v_phone IS NULL THEN RAISE EXCEPTION 'Verified mobile login required'; END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings
   WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  IF v_booking.sender_user_id IS NULL THEN RAISE EXCEPTION 'Sender account is not verified for this booking'; END IF;
  IF v_booking.sender_user_id=v_user THEN RAISE EXCEPTION 'Sender cannot accept as Receiver'; END IF;
  IF private.parcel_phone_last10(v_phone) IS DISTINCT FROM
     private.parcel_phone_last10(v_booking.parcel_details->>'receiver_phone') THEN
    RAISE EXCEPTION 'Your verified mobile does not match the invited Receiver number';
  END IF;
  IF v_booking.receiver_user_id IS NOT NULL AND v_booking.receiver_user_id<>v_user THEN
    RAISE EXCEPTION 'This parcel invitation was already accepted by another account';
  END IF;
  IF v_booking.status NOT IN ('pending','quoted','accepted') THEN
    RAISE EXCEPTION 'Parcel invitation is no longer available';
  END IF;
  UPDATE public.parcel_bookings
     SET receiver_user_id=v_user, receiver_accepted_at=coalesce(receiver_accepted_at,now())
   WHERE id=p_booking_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
   VALUES(v_user,'parcel_receiver_invitation_accepted','parcel_booking',p_booking_id,
     jsonb_build_object('receiver_user_id',v_user));
  RETURN jsonb_build_object('accepted',true,'booking_id',p_booking_id);
END; $$;
REVOKE ALL ON FUNCTION public.parcel_accept_recipient_invitation(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.parcel_accept_recipient_invitation(uuid) TO authenticated;

COMMENT ON COLUMN public.parcel_bookings.sender_user_id IS
  'Verified authenticated Sender account; set by insert trigger from auth.uid().';
COMMENT ON COLUMN public.parcel_bookings.receiver_user_id IS
  'Verified Receiver account; set only after matching phone accepts invitation.';


CREATE OR REPLACE FUNCTION public.parcel_list_my_recipient_invitations()
RETURNS TABLE(
  booking_id uuid, pickup text, drop_location text, booking_status text,
  sender_name text, receiver_name text, created_at timestamptz,
  receiver_accepted boolean, parcel_details jsonb
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_user uuid:=auth.uid(); v_phone text;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT phone INTO v_phone FROM auth.users
   WHERE id=v_user AND phone_confirmed_at IS NOT NULL;
  IF v_phone IS NULL THEN RAISE EXCEPTION 'Verified mobile login required'; END IF;
  RETURN QUERY
   SELECT pb.id,pb.pickup,pb.drop_location,pb.status,
     pb.parcel_details->>'sender_name',pb.parcel_details->>'receiver_name',pb.created_at,
     pb.receiver_user_id=v_user,pb.parcel_details
   FROM public.parcel_bookings pb
   WHERE private.parcel_phone_last10(pb.parcel_details->>'receiver_phone')
       = private.parcel_phone_last10(v_phone)
     AND pb.sender_user_id IS NOT NULL
     AND pb.sender_user_id<>v_user
     AND (pb.receiver_user_id IS NULL OR pb.receiver_user_id=v_user)
     AND pb.status IN ('pending','quoted','accepted','picked_up','in_transit')
   ORDER BY pb.created_at DESC LIMIT 50;
END; $$;
REVOKE ALL ON FUNCTION public.parcel_list_my_recipient_invitations() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.parcel_list_my_recipient_invitations() TO authenticated;


-- Replace the legacy Sharing-only verifier with route-aware verification.
CREATE OR REPLACE FUNCTION public.driver_verify_parcel_otp(
  p_booking_id uuid,p_challenge_type text,p_otp_hash text,
  p_delivery_proof_path text DEFAULT NULL,p_signature_path text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE
  v_driver uuid:=auth.uid();
  v_ch public.parcel_otp_challenges%ROWTYPE;
  v_row public.parcel_bookings%ROWTYPE;
  v_route_driver uuid;
  v_vehicle uuid;
BEGIN
  IF v_driver IS NULL THEN RETURN jsonb_build_object('ok',false,'code','login_required'); END IF;
  IF p_challenge_type NOT IN ('pickup','delivery') OR p_otp_hash IS NULL OR length(p_otp_hash)<>64 THEN
    RETURN jsonb_build_object('ok',false,'code','invalid_request');
  END IF;
  SELECT * INTO v_row FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','assigned_parcel_not_found'); END IF;

  IF v_row.assigned_route_type='personal' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_vehicle
      FROM public.driver_personal_outstation_routes
     WHERE id=v_row.assigned_route_id AND active=true
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.assigned_route_type='sharing' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.assigned_route_id AND status IN ('scheduled','started')
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.shared_trip_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.shared_trip_id AND status IN ('scheduled','started','active','published');
  END IF;
  v_route_driver:=coalesce(v_row.assigned_driver_id,v_route_driver);
  v_vehicle:=coalesce(v_row.assigned_vehicle_id,v_vehicle);
  IF v_route_driver IS NULL OR v_route_driver<>v_driver THEN
    RETURN jsonb_build_object('ok',false,'code','forbidden');
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver AND verification_status='approved')
     OR NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_vehicle AND active=true AND verification_status='approved') THEN
    RETURN jsonb_build_object('ok',false,'code','driver_not_approved');
  END IF;

  SELECT * INTO v_ch FROM public.parcel_otp_challenges
   WHERE parcel_booking_id=p_booking_id AND challenge_type=p_challenge_type FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','otp_not_found'); END IF;
  IF v_ch.driver_id<>v_driver THEN RETURN jsonb_build_object('ok',false,'code','forbidden'); END IF;
  IF v_ch.verified_at IS NOT NULL THEN RETURN jsonb_build_object('ok',false,'code','otp_already_used'); END IF;
  IF v_ch.expires_at<=now() THEN RETURN jsonb_build_object('ok',false,'code','otp_expired'); END IF;
  IF v_ch.attempts>=5 THEN RETURN jsonb_build_object('ok',false,'code','attempt_limit'); END IF;
  IF v_ch.otp_hash<>p_otp_hash THEN
    UPDATE public.parcel_otp_challenges SET attempts=attempts+1 WHERE id=v_ch.id;
    RETURN jsonb_build_object('ok',false,'code','incorrect_otp','attempts_remaining',greatest(0,4-v_ch.attempts));
  END IF;

  IF p_challenge_type='pickup' AND v_row.status='accepted' THEN
    UPDATE public.parcel_bookings SET status='picked_up' WHERE id=p_booking_id;
  ELSIF p_challenge_type='delivery' AND v_row.status='in_transit' THEN
    IF coalesce(trim(p_delivery_proof_path),'')='' OR coalesce(trim(p_signature_path),'')='' THEN
      RETURN jsonb_build_object('ok',false,'code','delivery_proof_required');
    END IF;
    IF split_part(p_delivery_proof_path,'/',1)<>v_driver::text
       OR split_part(p_signature_path,'/',1)<>v_driver::text
       OR NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='parcel-private' AND name=p_delivery_proof_path)
       OR NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='parcel-private' AND name=p_signature_path) THEN
      RETURN jsonb_build_object('ok',false,'code','invalid_delivery_proof');
    END IF;
    UPDATE public.parcel_bookings SET status='delivered',delivered_at=now(),
      delivery_proof_path=p_delivery_proof_path,delivery_signature_path=p_signature_path
     WHERE id=p_booking_id;
  ELSE
    RETURN jsonb_build_object('ok',false,'code','invalid_parcel_status');
  END IF;
  UPDATE public.parcel_otp_challenges SET verified_at=now() WHERE id=v_ch.id AND verified_at IS NULL;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
   VALUES(v_driver,'parcel_'||p_challenge_type||'_otp_verified','parcel_booking',p_booking_id,
     jsonb_build_object('delivery_proof_path',p_delivery_proof_path,'signature_path',p_signature_path));
  RETURN jsonb_build_object('ok',true,'parcel_status',CASE WHEN p_challenge_type='pickup' THEN 'picked_up' ELSE 'delivered' END);
END; $$;
REVOKE ALL ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) TO authenticated,service_role;


-- Protect account bindings against direct client UPDATEs. A Receiver may only
-- bind their own verified account once; this is equivalent to accepting the
-- invitation and cannot be reassigned or cleared afterward.
CREATE OR REPLACE FUNCTION public.parcel_guard_account_binding_update()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_phone text;
BEGIN
  IF NEW.sender_user_id IS DISTINCT FROM OLD.sender_user_id THEN
    RAISE EXCEPTION 'Sender account binding is immutable';
  END IF;

  IF NEW.receiver_user_id IS DISTINCT FROM OLD.receiver_user_id THEN
    IF OLD.receiver_user_id IS NOT NULL OR NEW.receiver_user_id IS NULL
       OR auth.uid() IS NULL OR NEW.receiver_user_id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'Receiver account can only be bound once by its own account';
    END IF;
    SELECT phone INTO v_phone FROM auth.users
     WHERE id=auth.uid() AND phone_confirmed_at IS NOT NULL;
    IF v_phone IS NULL OR private.parcel_phone_last10(v_phone)
         IS DISTINCT FROM private.parcel_phone_last10(NEW.parcel_details->>'receiver_phone') THEN
      RAISE EXCEPTION 'Receiver mobile must match the verified login mobile';
    END IF;
    IF NEW.receiver_accepted_at IS NULL OR NEW.status NOT IN ('pending','quoted','accepted') THEN
      RAISE EXCEPTION 'Valid active Receiver invitation acceptance required';
    END IF;
    NEW.receiver_accepted_at := coalesce(NEW.receiver_accepted_at, now());
  ELSIF NEW.receiver_accepted_at IS DISTINCT FROM OLD.receiver_accepted_at THEN
    RAISE EXCEPTION 'Receiver acceptance timestamp is immutable';
  END IF;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS parcel_guard_account_binding_before_update ON public.parcel_bookings;
CREATE TRIGGER parcel_guard_account_binding_before_update
BEFORE UPDATE OF sender_user_id,receiver_user_id,receiver_accepted_at ON public.parcel_bookings
FOR EACH ROW EXECUTE FUNCTION public.parcel_guard_account_binding_update();

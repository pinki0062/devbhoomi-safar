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

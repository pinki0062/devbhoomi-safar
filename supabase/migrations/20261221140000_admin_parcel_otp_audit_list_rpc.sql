-- Keep the existing Parcel OTP report RPC return contract unchanged.
-- Earlier migration 20261220144500 already creates this function signature.
-- PostgreSQL cannot CREATE OR REPLACE a function with a changed TABLE return type.
-- Expose metadata only; never return OTP hashes or codes.
CREATE OR REPLACE FUNCTION public.admin_list_parcel_otp_status()
RETURNS TABLE (
  parcel_booking_id uuid,
  challenge_type text,
  driver_id uuid,
  attempts integer,
  expires_at timestamptz,
  verified_at timestamptz,
  created_at timestamptz,
  is_expired boolean,
  is_verified boolean
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management' USING errcode = '42501';
  END IF;

  RETURN QUERY
  SELECT
    poc.parcel_booking_id,
    poc.challenge_type,
    poc.driver_id,
    poc.attempts,
    poc.expires_at,
    poc.verified_at,
    poc.created_at,
    (poc.verified_at IS NULL AND poc.expires_at <= now()) AS is_expired,
    (poc.verified_at IS NOT NULL) AS is_verified
  FROM public.parcel_otp_challenges poc
  ORDER BY poc.created_at DESC
  LIMIT 500;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_parcel_otp_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_parcel_otp_status() TO authenticated;

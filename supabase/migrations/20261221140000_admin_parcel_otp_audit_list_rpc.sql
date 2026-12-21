-- Admin-only, redacted Parcel OTP audit list.
-- Never return OTP codes or hashes to the Admin client.
CREATE OR REPLACE FUNCTION public.admin_list_parcel_otp_status()
RETURNS TABLE (
  parcel_booking_id uuid,
  challenge_type text,
  is_verified boolean,
  is_expired boolean,
  attempts integer,
  expires_at timestamptz,
  verified_at timestamptz
)
LANGUAGE plpgsql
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
    (poc.verified_at IS NOT NULL) AS is_verified,
    (poc.verified_at IS NULL AND poc.expires_at <= now()) AS is_expired,
    poc.attempts,
    poc.expires_at,
    poc.verified_at
  FROM public.parcel_otp_challenges poc
  ORDER BY poc.created_at DESC
  LIMIT 500;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_parcel_otp_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_parcel_otp_status() TO authenticated;

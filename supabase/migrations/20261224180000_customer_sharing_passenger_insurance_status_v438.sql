-- v438: Customer-scoped read access for their own Sharing Taxi passenger insurance status.
-- Branch-only. Do NOT apply to Live/Production Supabase without explicit approval.
CREATE OR REPLACE FUNCTION public.get_my_sharing_passenger_insurance()
RETURNS TABLE(
  passenger_id uuid,
  booking_id uuid,
  trip_id uuid,
  seat_code text,
  full_name text,
  insurance_status text,
  provider_key text,
  policy_reference text,
  issued_at timestamptz,
  updated_at timestamptz
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Login required' USING ERRCODE='42501';
  END IF;
  RETURN QUERY
  SELECT p.id,p.booking_id,p.trip_id,p.seat_code,p.full_name,
         i.status,i.provider_key,i.policy_reference,i.issued_at,i.updated_at
  FROM public.sharing_booking_passengers p
  JOIN public.sharing_passenger_insurance i ON i.passenger_id=p.id
  WHERE p.customer_id=auth.uid()
  ORDER BY p.created_at DESC
  LIMIT 500;
END
$function$;
REVOKE ALL ON FUNCTION public.get_my_sharing_passenger_insurance() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.get_my_sharing_passenger_insurance() TO authenticated;
NOTIFY pgrst, 'reload schema';

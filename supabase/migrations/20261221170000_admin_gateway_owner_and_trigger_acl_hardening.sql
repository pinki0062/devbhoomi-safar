-- Admin security alignment (source-only until separately approved for Supabase).
-- 1) Payment Gateway settings are Owner-only at the database RPC boundary,
--    not merely hidden from Operator navigation.
-- 2) The service-switch function is a trigger-only SECURITY DEFINER function.
--    Client roles do not need EXECUTE to fire the already-created triggers.

CREATE OR REPLACE FUNCTION public.admin_get_payment_gateway_settings()
RETURNS TABLE(
  provider text,
  environment text,
  connection_status text,
  merchant_id text,
  key_id text,
  collect_security_deposits boolean,
  driver_deposit_enabled boolean,
  hotel_owner_deposit_enabled boolean,
  vehicle_owner_deposit_enabled boolean,
  secret_configured boolean,
  webhook_configured boolean,
  notes text,
  updated_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.admin_accounts a
    WHERE a.user_id = auth.uid()
      AND a.active = true
      AND lower(a.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Only active Admin Owner can view Payment Gateway settings'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT s.provider,
         s.environment,
         s.connection_status,
         s.merchant_id,
         s.key_id,
         s.collect_security_deposits,
         s.driver_deposit_enabled,
         s.hotel_owner_deposit_enabled,
         s.vehicle_owner_deposit_enabled,
         s.secret_configured,
         s.webhook_configured,
         s.notes,
         s.updated_at
  FROM public.payment_gateway_settings s
  WHERE s.id = true;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_get_payment_gateway_settings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_payment_gateway_settings() TO authenticated;

-- This routine is attached only to BEFORE INSERT triggers. Revoke direct
-- PostgREST execution without affecting trigger invocation or service logic.
DO $$
BEGIN
  IF to_regprocedure('public.enforce_platform_service_enabled_on_booking()') IS NOT NULL THEN
    EXECUTE 'REVOKE ALL ON FUNCTION public.enforce_platform_service_enabled_on_booking() FROM PUBLIC, anon, authenticated';
  END IF;
END;
$$;

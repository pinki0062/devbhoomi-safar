BEGIN;
UPDATE public.partner_security_settings
SET enabled = false, driver_amount = 0, hotel_owner_amount = 0, vehicle_owner_amount = 0, updated_at = now()
WHERE id = true;
DROP TRIGGER IF EXISTS trg_enforce_vehicle_owner_security_deposit ON public.vehicles;
DROP FUNCTION IF EXISTS public.enforce_vehicle_owner_security_deposit();
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric,numeric) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric) FROM PUBLIC, anon, authenticated;
COMMIT;

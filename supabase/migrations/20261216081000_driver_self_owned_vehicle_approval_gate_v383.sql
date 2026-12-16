-- Allow a driver to register and obtain approval for their own vehicle
-- without requiring a separate vehicle_owner_profiles record.
-- Third-party/partner-owned vehicles still require an approved Vehicle Owner.
CREATE OR REPLACE FUNCTION private.enforce_vehicle_owner_approval_gate()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_owner_status text;
  v_driver_status text;
BEGIN
  IF NEW.verification_status='approved' OR NEW.active IS TRUE THEN
    IF NEW.owner_id IS NULL THEN
      RAISE EXCEPTION 'Vehicle Owner must be linked before this vehicle can be approved or activated';
    END IF;

    IF NEW.owner_id = NEW.driver_id THEN
      SELECT verification_status INTO v_driver_status
      FROM public.driver_profiles
      WHERE user_id = NEW.driver_id;

      IF v_driver_status IS NULL OR v_driver_status NOT IN ('pending','approved') THEN
        RAISE EXCEPTION 'Self-owned driver vehicle requires a valid pending or approved Driver Profile';
      END IF;
    ELSE
      SELECT verification_status INTO v_owner_status
      FROM public.vehicle_owner_profiles
      WHERE user_id = NEW.owner_id;

      IF v_owner_status IS DISTINCT FROM 'approved' THEN
        RAISE EXCEPTION 'A separately owned vehicle requires an approved Vehicle Owner profile';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

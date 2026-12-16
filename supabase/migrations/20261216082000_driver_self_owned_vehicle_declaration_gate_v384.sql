-- Self-owned driver vehicles require the driver's declaration only.
-- A separate vehicle_owner declaration remains mandatory for a different owner.
CREATE OR REPLACE FUNCTION private.enforce_partner_registration_declaration()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
BEGIN
  IF TG_TABLE_NAME='driver_profiles' THEN
    PERFORM private.require_partner_declaration(NEW.user_id,'driver');
  ELSIF TG_TABLE_NAME='hotels' THEN
    PERFORM private.require_partner_declaration(NEW.owner_id,'hotel_owner');
  ELSIF TG_TABLE_NAME='vehicles' THEN
    PERFORM private.require_partner_declaration(NEW.driver_id,'driver');
    IF NEW.owner_id IS NOT NULL AND NEW.owner_id <> NEW.driver_id THEN
      PERFORM private.require_partner_declaration(NEW.owner_id,'vehicle_owner');
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

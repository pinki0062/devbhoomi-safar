-- Prevent hotel owners from self-approving or transferring hotel records.
CREATE OR REPLACE FUNCTION private.guard_hotel_owner_update_fields()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF private.admin_has_permission('hotel_verification') THEN
    RETURN NEW;
  END IF;

  IF OLD.owner_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Hotel owner access required';
  END IF;

  NEW.id := OLD.id;
  NEW.owner_id := OLD.owner_id;
  NEW.approval_status := OLD.approval_status;
  NEW.created_at := OLD.created_at;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_guard_hotel_owner_update_fields ON public.hotels;
CREATE TRIGGER trg_guard_hotel_owner_update_fields
BEFORE UPDATE ON public.hotels
FOR EACH ROW
EXECUTE FUNCTION private.guard_hotel_owner_update_fields();

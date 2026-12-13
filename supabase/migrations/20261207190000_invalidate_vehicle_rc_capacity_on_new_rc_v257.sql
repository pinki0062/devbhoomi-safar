-- v257: A newly submitted or re-reviewed latest RC invalidates prior capacity approval.
-- Apply only after reviewing the target schema and testing in a staging project.
CREATE OR REPLACE FUNCTION public.invalidate_vehicle_capacity_on_latest_rc_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $function$
BEGIN
  IF NEW.document_type IS DISTINCT FROM 'rc' THEN
    RETURN NEW;
  END IF;

  -- Only the latest RC controls the vehicle. Changes to older historical rows
  -- must not invalidate a newer, already-reviewed RC.
  IF EXISTS (
    SELECT 1
    FROM public.driver_documents newer
    WHERE newer.driver_id = NEW.driver_id
      AND newer.document_type = 'rc'
      AND (newer.created_at, newer.id) > (NEW.created_at, NEW.id)
  ) THEN
    RETURN NEW;
  END IF;

  -- Any change to the latest RC requires a fresh human capacity check,
  -- even if the document itself has just been approved.
  UPDATE public.vehicles v
  SET active = false,
      verification_status = 'pending',
      rc_passenger_capacity = NULL,
      rc_capacity_verified = false,
      rc_capacity_verified_by = NULL,
      rc_capacity_verified_at = NULL
  WHERE v.driver_id = NEW.driver_id
    AND (
      v.active IS TRUE
      OR v.verification_status = 'approved'
      OR v.rc_capacity_verified IS TRUE
    );

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS driver_documents_latest_rc_capacity_invalidation ON public.driver_documents;
CREATE TRIGGER driver_documents_latest_rc_capacity_invalidation
AFTER INSERT OR UPDATE
ON public.driver_documents
FOR EACH ROW
EXECUTE FUNCTION public.invalidate_vehicle_capacity_on_latest_rc_change();

REVOKE ALL ON FUNCTION public.invalidate_vehicle_capacity_on_latest_rc_change() FROM PUBLIC, anon, authenticated;

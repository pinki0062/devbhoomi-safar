-- v256: Database-level RC capacity gate. This closes activation paths that
-- update vehicles indirectly (for example, bulk driver approval RPCs).
-- Review against the target schema before applying to the live Supabase project.

CREATE OR REPLACE FUNCTION public.enforce_vehicle_rc_capacity_before_activation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $function$
DECLARE
  v_latest_rc_status text;
BEGIN
  IF NEW.active IS TRUE OR NEW.verification_status = 'approved' THEN
    SELECT d.review_status
      INTO v_latest_rc_status
    FROM public.driver_documents d
    WHERE d.driver_id = NEW.driver_id
      AND d.document_type = 'rc'
    ORDER BY d.created_at DESC, d.id DESC
    LIMIT 1;

    IF NEW.rc_capacity_verified IS DISTINCT FROM TRUE
       OR NEW.rc_passenger_capacity IS NULL
       OR NEW.seats IS DISTINCT FROM NEW.rc_passenger_capacity
       OR NEW.rc_capacity_verified_by IS NULL
       OR NEW.rc_capacity_verified_at IS NULL
       OR v_latest_rc_status IS DISTINCT FROM 'approved' THEN
      RAISE EXCEPTION 'Vehicle cannot be approved or activated until the latest RC is approved and Admin verifies passenger capacity';
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS vehicles_rc_capacity_activation_gate ON public.vehicles;
CREATE TRIGGER vehicles_rc_capacity_activation_gate
BEFORE INSERT OR UPDATE OF active, verification_status, rc_passenger_capacity,
  rc_capacity_verified, rc_capacity_verified_by, rc_capacity_verified_at,
  seats, driver_id
ON public.vehicles
FOR EACH ROW
EXECUTE FUNCTION public.enforce_vehicle_rc_capacity_before_activation();

-- Safely disable any legacy vehicle that does not meet the new RC gate.
UPDATE public.vehicles v
SET active = false
WHERE v.active IS TRUE
  AND (
    v.rc_capacity_verified IS DISTINCT FROM TRUE
    OR v.rc_passenger_capacity IS NULL
    OR v.seats IS DISTINCT FROM v.rc_passenger_capacity
    OR v.rc_capacity_verified_by IS NULL
    OR v.rc_capacity_verified_at IS NULL
    OR NOT EXISTS (
      SELECT 1
      FROM public.driver_documents d
      WHERE d.driver_id = v.driver_id
        AND d.document_type = 'rc'
        AND d.review_status = 'approved'
        AND d.id = (
          SELECT d2.id
          FROM public.driver_documents d2
          WHERE d2.driver_id = v.driver_id AND d2.document_type = 'rc'
          ORDER BY d2.created_at DESC, d2.id DESC
          LIMIT 1
        )
    )
  );

REVOKE ALL ON FUNCTION public.enforce_vehicle_rc_capacity_before_activation() FROM PUBLIC, anon, authenticated;

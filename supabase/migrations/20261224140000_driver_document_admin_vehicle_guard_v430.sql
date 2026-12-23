-- v430: Enforce vehicle linkage and validity at Admin approval time.
-- Branch-only. Do not apply to Live Supabase without explicit approval.
CREATE OR REPLACE FUNCTION public.guard_driver_document_vehicle_binding()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
DECLARE v_vehicle_driver uuid; v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
BEGIN
  IF NEW.document_type IN ('rc','pollution','insurance','fitness') THEN
    IF NEW.vehicle_id IS NULL THEN
      IF TG_OP='INSERT' OR NEW.review_status='approved' THEN
        RAISE EXCEPTION 'Vehicle document approval requires an exact vehicle link. Legacy unlinked documents cannot be approved.';
      END IF;
      RETURN NEW;
    END IF;

    SELECT v.driver_id INTO v_vehicle_driver
    FROM public.vehicles v
    WHERE v.id=NEW.vehicle_id
    FOR KEY SHARE;

    IF v_vehicle_driver IS DISTINCT FROM NEW.driver_id THEN
      RAISE EXCEPTION 'Selected vehicle does not belong to this driver.';
    END IF;

    IF NEW.review_status='approved'
       AND NEW.document_type IN ('pollution','insurance','fitness')
       AND (NEW.expires_at IS NULL OR NEW.expires_at < v_today) THEN
      RAISE EXCEPTION 'Pollution, Insurance and Fitness documents need a valid expiry date before Admin approval.';
    END IF;
  ELSIF NEW.vehicle_id IS NOT NULL THEN
    RAISE EXCEPTION 'Aadhaar, Driving Licence and Live Photo are driver-level documents and must not be linked to a vehicle.';
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_driver_document_vehicle_binding ON public.driver_documents;
CREATE TRIGGER trg_driver_document_vehicle_binding
BEFORE INSERT OR UPDATE OF driver_id,document_type,vehicle_id,review_status
ON public.driver_documents
FOR EACH ROW
EXECUTE FUNCTION public.guard_driver_document_vehicle_binding();
REVOKE ALL ON FUNCTION public.guard_driver_document_vehicle_binding() FROM PUBLIC,anon,authenticated;

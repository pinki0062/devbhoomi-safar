-- v427: Bind vehicle regulatory documents to the exact vehicle.
-- Branch-only. Do not apply to Live Supabase without explicit approval.
ALTER TABLE public.driver_documents
  ADD COLUMN IF NOT EXISTS vehicle_id uuid REFERENCES public.vehicles(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS idx_driver_documents_vehicle_type_latest
  ON public.driver_documents(vehicle_id, document_type, created_at DESC)
  WHERE vehicle_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.guard_driver_document_vehicle_binding()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
DECLARE
  v_vehicle_driver uuid;
BEGIN
  IF NEW.document_type IN ('rc','pollution','insurance','fitness') THEN
    IF NEW.vehicle_id IS NULL THEN
      RAISE EXCEPTION 'RC, Pollution, Insurance and Fitness documents must be linked to a specific vehicle.';
    END IF;
    SELECT v.driver_id INTO v_vehicle_driver
    FROM public.vehicles v
    WHERE v.id=NEW.vehicle_id
    FOR KEY SHARE;
    IF v_vehicle_driver IS DISTINCT FROM NEW.driver_id THEN
      RAISE EXCEPTION 'Selected vehicle does not belong to this driver.';
    END IF;
  ELSIF NEW.vehicle_id IS NOT NULL THEN
    RAISE EXCEPTION 'Aadhaar, Driving Licence and Live Photo are driver-level documents and must not be linked to a vehicle.';
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_driver_document_vehicle_binding ON public.driver_documents;
CREATE TRIGGER trg_driver_document_vehicle_binding
BEFORE INSERT OR UPDATE OF driver_id,document_type,vehicle_id
ON public.driver_documents
FOR EACH ROW
EXECUTE FUNCTION public.guard_driver_document_vehicle_binding();

REVOKE ALL ON FUNCTION public.guard_driver_document_vehicle_binding() FROM PUBLIC,anon,authenticated;

-- All registered vehicles must independently have current, approved regulatory
-- documents. Driver-level identity/licence/live-photo remain shared.
CREATE OR REPLACE FUNCTION public.driver_documents_are_current(
  p_driver_id uuid,
  p_at timestamptz DEFAULT now()
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
  WITH required_driver_types(document_type) AS (
    VALUES ('identity'::text),('license'::text),('live_photo'::text)
  ),
  latest_driver AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id=p_driver_id AND d.vehicle_id IS NULL
    ORDER BY d.document_type,d.created_at DESC,d.id DESC
  ),
  vehicle_rows AS (
    SELECT v.id AS vehicle_id
    FROM public.vehicles v
    WHERE v.driver_id=p_driver_id
  ),
  required_vehicle_types(document_type) AS (
    VALUES ('rc'::text),('pollution'::text),('insurance'::text),('fitness'::text)
  ),
  latest_vehicle AS (
    SELECT DISTINCT ON (d.vehicle_id,d.document_type)
      d.vehicle_id,d.document_type,d.review_status,d.expires_at
    FROM public.driver_documents d
    JOIN vehicle_rows v ON v.vehicle_id=d.vehicle_id
    WHERE d.driver_id=p_driver_id
    ORDER BY d.vehicle_id,d.document_type,d.created_at DESC,d.id DESC
  )
  SELECT p_driver_id IS NOT NULL
    AND EXISTS (SELECT 1 FROM vehicle_rows)
    AND NOT EXISTS (
      SELECT 1 FROM required_driver_types r
      LEFT JOIN latest_driver l USING(document_type)
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (l.document_type='license' AND l.expires_at IS NULL)
         OR (l.expires_at IS NOT NULL AND l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
    )
    AND NOT EXISTS (
      SELECT 1
      FROM vehicle_rows v
      CROSS JOIN required_vehicle_types r
      LEFT JOIN latest_vehicle l
        ON l.vehicle_id=v.vehicle_id AND l.document_type=r.document_type
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (
           r.document_type IN ('pollution','insurance','fitness')
           AND (l.expires_at IS NULL
                OR l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
         )
    );
$function$;

REVOKE ALL ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) TO authenticated;

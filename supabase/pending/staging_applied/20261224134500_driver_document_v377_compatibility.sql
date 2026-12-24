-- Staging v377 repair only; apply to the approved test project, never Production automatically.
-- Empty table checked before adding the approved vehicle/document mapping.
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM public.driver_documents) THEN
    RAISE EXCEPTION 'Staging docs changed since preflight; inspect before migration';
  END IF;
END $$;
ALTER TABLE public.driver_documents
  ADD COLUMN IF NOT EXISTS vehicle_id uuid REFERENCES public.vehicles(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS expires_at date;
ALTER TABLE public.driver_documents DROP CONSTRAINT driver_documents_document_type_check;
ALTER TABLE public.driver_documents ADD CONSTRAINT driver_documents_document_type_check
  CHECK (document_type IN ('license','rc','identity','other','pollution','insurance','live_photo','fitness'));
CREATE INDEX IF NOT EXISTS idx_driver_documents_vehicle_type_latest
  ON public.driver_documents(vehicle_id,document_type,created_at DESC) WHERE vehicle_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_driver_documents_expiry
  ON public.driver_documents(expires_at) WHERE expires_at IS NOT NULL;

-- Preserve the pre-existing expiry reminder/approval columns while accepting the v377 field.
CREATE OR REPLACE FUNCTION private.sync_driver_document_expiry_v377()
RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
  IF TG_OP='UPDATE' AND NEW.expires_on IS DISTINCT FROM OLD.expires_on
      AND NEW.expires_at IS NOT DISTINCT FROM OLD.expires_at THEN
    NEW.expires_at:=NEW.expires_on;
  ELSIF TG_OP='INSERT' THEN
    NEW.expires_at:=COALESCE(NEW.expires_at,NEW.expires_on);
  END IF;
  NEW.expires_on:=NEW.expires_at;
  NEW.expiry_applicable:=NEW.expires_at IS NOT NULL OR NEW.document_type IN ('license','pollution','insurance','fitness');
  IF NEW.document_type IN ('license','pollution','insurance','fitness')
      AND (NEW.expires_at IS NULL OR ((TG_OP='INSERT' OR NEW.review_status='approved')
           AND NEW.expires_at < (now() AT TIME ZONE 'Asia/Kolkata')::date)) THEN
    RAISE EXCEPTION 'A valid expiry date is required for Licence, Pollution, Insurance and Fitness documents.';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.sync_driver_document_expiry_v377() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_00_driver_document_expiry_sync BEFORE INSERT OR UPDATE OF expires_at,expires_on,expiry_applicable,review_status,document_type
ON public.driver_documents FOR EACH ROW EXECUTE FUNCTION private.sync_driver_document_expiry_v377();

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
-- v429: Re-uploading any mandatory document invalidates previous driver approval.
-- Branch-only. Do not apply to Live Supabase without explicit approval.
CREATE OR REPLACE FUNCTION public.guard_driver_required_document_upload()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,private,pg_temp
AS $function$
DECLARE v_status text;
BEGIN
  IF NEW.document_type IN ('identity','license','rc','pollution','insurance','fitness','live_photo') THEN
    SELECT verification_status INTO v_status
    FROM public.driver_profiles
    WHERE user_id=NEW.driver_id
    FOR UPDATE;

    IF v_status='approved' THEN
      UPDATE public.driver_profiles
      SET verification_status='pending',online=false
      WHERE user_id=NEW.driver_id;

      UPDATE public.vehicles SET active=false WHERE driver_id=NEW.driver_id;

      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
      VALUES(auth.uid(),'driver_auto_returned_to_pending','driver',NEW.driver_id,
        jsonb_build_object(
          'reason','required_document_reuploaded',
          'document_type',NEW.document_type,
          'document_id',NEW.id,
          'vehicle_id',NEW.vehicle_id,
          'required_driver_documents',ARRAY['identity','license','live_photo'],
          'required_vehicle_documents',ARRAY['rc','pollution','insurance','fitness']
        ));
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION public.guard_driver_required_document_upload() FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.driver_documents_are_current_v377(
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


REVOKE ALL ON FUNCTION private.driver_documents_are_current_v377(uuid,timestamptz) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.guard_driver_profile_approval_v377()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,private,pg_temp AS $$
BEGIN
  IF NEW.verification_status='approved' AND NOT private.driver_documents_are_current_v377(NEW.user_id,now()) THEN
    RAISE EXCEPTION 'Driver approval requires current approved driver documents and each vehicle’s exact current approved documents.';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_driver_profile_approval_v377() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER trg_driver_profile_approval_v377 BEFORE INSERT OR UPDATE OF verification_status
ON public.driver_profiles FOR EACH ROW EXECUTE FUNCTION private.guard_driver_profile_approval_v377();
NOTIFY pgrst, 'reload schema';

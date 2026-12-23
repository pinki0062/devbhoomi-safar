-- v426: Harden driver document approval on the server.
-- Branch-only. Do not apply to Live Supabase without explicit approval.
-- Vehicle-specific RC/insurance/pollution/fitness mapping is handled in a
-- separate follow-up migration so this guard does not guess vehicle ownership.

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
  WITH required_types(document_type) AS (
    VALUES
      ('identity'::text),
      ('license'::text),
      ('rc'::text),
      ('pollution'::text),
      ('insurance'::text),
      ('fitness'::text),
      ('live_photo'::text)
  ),
  latest AS (
    SELECT DISTINCT ON (d.document_type)
      d.document_type,
      d.review_status,
      d.expires_at
    FROM public.driver_documents d
    WHERE d.driver_id = p_driver_id
    ORDER BY d.document_type, d.created_at DESC, d.id DESC
  )
  SELECT p_driver_id IS NOT NULL
    AND NOT EXISTS (
      SELECT 1
      FROM required_types r
      LEFT JOIN latest l USING (document_type)
      WHERE l.document_type IS NULL
         OR l.review_status IS DISTINCT FROM 'approved'
         OR (
           r.document_type IN ('license','pollution','insurance','fitness')
           AND l.expires_at IS NULL
         )
         OR (
           l.expires_at IS NOT NULL
           AND l.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date
         )
    );
$function$;

REVOKE ALL ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) TO authenticated;

-- Admin cannot approve an expired or expiry-less time-bound document.
-- Re-check the full mandatory set whenever a driver profile is approved.
CREATE OR REPLACE FUNCTION public.enforce_driver_identity_and_document_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
DECLARE
  v_driver_id uuid;
  v_today date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
BEGIN
  IF TG_TABLE_NAME = 'driver_profiles' THEN
    IF NEW.verification_status = 'approved'
       AND OLD.verification_status IS DISTINCT FROM 'approved' THEN
      v_driver_id := NEW.user_id;
      IF NOT public.driver_documents_are_current(v_driver_id, now()) THEN
        RAISE EXCEPTION 'Driver approval blocked: Aadhaar, Driving Licence, each vehicle's RC, Pollution, Insurance, Fitness Certificate and Live Photo must all be latest, Admin-approved and valid.';
      END IF;
    END IF;
    RETURN NEW;
  ELSIF TG_TABLE_NAME = 'driver_documents' THEN
    IF NEW.review_status = 'approved'
       AND NEW.document_type IN ('license','rc','pollution','insurance','fitness')
       AND (NEW.expires_at IS NULL OR NEW.expires_at < v_today) THEN
      RAISE EXCEPTION 'Expired or expiry-date-missing document cannot be approved.';
    END IF;
    RETURN NEW;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_driver_identity_approval_guard ON public.driver_profiles;
CREATE TRIGGER trg_driver_identity_approval_guard
BEFORE UPDATE OF verification_status ON public.driver_profiles
FOR EACH ROW
EXECUTE FUNCTION public.enforce_driver_identity_and_document_approval();

DROP TRIGGER IF EXISTS trg_driver_document_expiry_approval_guard ON public.driver_documents;
CREATE TRIGGER trg_driver_document_expiry_approval_guard
BEFORE UPDATE OF review_status ON public.driver_documents
FOR EACH ROW
EXECUTE FUNCTION public.enforce_driver_identity_and_document_approval();

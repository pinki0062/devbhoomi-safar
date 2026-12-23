-- v424: Driver/vehicle document expiry alerts and server-side booking lock.
-- Branch-only. Do not apply to production without explicit approval.
ALTER TABLE public.driver_documents
  ADD COLUMN IF NOT EXISTS expires_at date;

CREATE INDEX IF NOT EXISTS idx_driver_documents_expiry
  ON public.driver_documents(expires_at)
  WHERE expires_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.driver_documents_are_current(p_driver_id uuid, p_at timestamptz DEFAULT now())
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
  SELECT p_driver_id IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.driver_documents d WHERE d.driver_id=p_driver_id)
    AND EXISTS (SELECT 1 FROM public.driver_documents f WHERE f.driver_id=p_driver_id AND f.document_type='fitness')
    AND EXISTS (SELECT 1 FROM public.driver_documents i WHERE i.driver_id=p_driver_id AND i.document_type='identity')
    AND NOT EXISTS (
      SELECT 1
      FROM (
        SELECT DISTINCT ON (d.document_type) d.document_type,d.review_status,d.expires_at
        FROM public.driver_documents d
        WHERE d.driver_id=p_driver_id
        ORDER BY d.document_type,d.created_at DESC,d.id DESC
      ) latest
      WHERE latest.review_status <> 'approved'
         OR (latest.expires_at IS NOT NULL AND latest.expires_at < (p_at AT TIME ZONE 'Asia/Kolkata')::date)
         OR (latest.document_type IN ('license','insurance','pollution','fitness') AND latest.expires_at IS NULL)
    );
$$;
REVOKE ALL ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_documents_are_current(uuid,timestamptz) TO authenticated;

-- One common server-side guard is used by all dispatch/acceptance paths.
CREATE OR REPLACE FUNCTION public.driver_require_current_documents(p_driver_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
 IF NOT public.driver_documents_are_current(p_driver_id,now()) THEN
   RAISE EXCEPTION 'आपके Driver/Vehicle documents में कोई document expire है या उसकी expiry date दर्ज नहीं है। नया document upload कराकर Admin approval लें; तब तक booking बंद है।';
 END IF;
END $$;
REVOKE ALL ON FUNCTION public.driver_require_current_documents(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_require_current_documents(uuid) TO authenticated;

-- Guard Taxi booking acceptance, including replacement driver actual operator.
DO $$
DECLARE d text; anchor text;
BEGIN
 SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO d;
 anchor := '  -- Serialize accept attempts per driver to prevent concurrent schedule-overlap races.';
 IF position(anchor in d)=0 THEN RAISE EXCEPTION 'Taxi acceptance guard anchor missing'; END IF;
 d:=replace(d,anchor, '  PERFORM public.driver_require_current_documents(v_driver_id);' || chr(10) || anchor);
 EXECUTE d;
END $$;

-- Guard Local Taxi dispatch at candidate selection and final revalidation.
DO $$
DECLARE d text; old text; new text;
BEGIN
 SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO d;
 old := 'where dp.verification_status=''approved'' and dp.online=true';
 new := old || chr(10) || '          and public.driver_documents_are_current(dp.user_id,now())';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'Local dispatch candidate driver anchor missing'; END IF;
 d:=replace(d,old,new);
 old := 'where dp.user_id=v_driver and dp.verification_status=''approved'' and dp.online=true';
 new := old || chr(10) || '        and public.driver_documents_are_current(dp.user_id,now())';
 IF position(old in d)=0 THEN RAISE EXCEPTION 'Local dispatch current candidate anchor missing'; END IF;
 d:=replace(d,old,new);
 EXECUTE d;
END $$;

-- Guard Sharing Trip publishing.
DO $$
DECLARE d text; anchor text;
BEGIN
 SELECT pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) INTO d;
 anchor := '  IF NOT EXISTS (';
 IF position(anchor in d)=0 THEN RAISE EXCEPTION 'Sharing Trip driver approval anchor missing'; END IF;
 d:=replace(d,anchor,'  PERFORM public.driver_require_current_documents(auth.uid());' || chr(10) || anchor);
 EXECUTE d;
END $$;

-- Require an approved Aadhaar identity document before a driver can be approved.
-- Aadhaar is non-expiring; upload a masked Aadhaar copy where available.
CREATE OR REPLACE FUNCTION public.enforce_driver_identity_and_document_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
DECLARE v_driver_id uuid;
BEGIN
  IF TG_TABLE_NAME='driver_profiles' THEN
    IF NEW.verification_status='approved' AND OLD.verification_status IS DISTINCT FROM 'approved' THEN
      v_driver_id:=NEW.user_id;
      IF NOT public.driver_documents_are_current(v_driver_id,now()) THEN
        RAISE EXCEPTION 'Driver approval रोक दिया गया: Aadhaar, Driving Licence, Fitness और अन्य आवश्यक documents की नवीनतम copies Admin-approved और valid होनी चाहिए।';
      END IF;
    END IF;
    RETURN NEW;
  END IF;
  IF TG_TABLE_NAME='driver_documents' THEN
    IF NEW.review_status='approved' THEN
      IF NEW.document_type IN ('license','insurance','pollution','fitness')
         AND (NEW.expires_at IS NULL OR NEW.expires_at < (now() AT TIME ZONE 'Asia/Kolkata')::date) THEN
        RAISE EXCEPTION 'Expired या बिना expiry date वाला document approve नहीं किया जा सकता।';
      END IF;
    END IF;
    RETURN NEW;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_driver_identity_approval_guard ON public.driver_profiles;
CREATE TRIGGER trg_driver_identity_approval_guard
BEFORE UPDATE OF verification_status ON public.driver_profiles
FOR EACH ROW EXECUTE FUNCTION public.enforce_driver_identity_and_document_approval();

DROP TRIGGER IF EXISTS trg_driver_document_expiry_approval_guard ON public.driver_documents;
CREATE TRIGGER trg_driver_document_expiry_approval_guard
BEFORE UPDATE OF review_status ON public.driver_documents
FOR EACH ROW EXECUTE FUNCTION public.enforce_driver_identity_and_document_approval();

-- Alert driver seven days before expiry and daily after expiry until a renewed
-- document is uploaded and approved. Notifications are idempotent per document/day.
CREATE TABLE IF NOT EXISTS public.driver_document_expiry_alert_log (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 document_id uuid NOT NULL REFERENCES public.driver_documents(id) ON DELETE CASCADE,
 driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE CASCADE,
 alert_kind text NOT NULL CHECK (alert_kind IN ('seven_day','expired')),
 alert_day date NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(document_id,alert_kind)
);
ALTER TABLE public.driver_document_expiry_alert_log ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.driver_document_expiry_alert_log FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.process_driver_document_expiry_alerts()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE d record; n integer:=0; k text; title_text text; body_text text;
BEGIN
 FOR d IN
  SELECT dd.id,dd.driver_id,dd.document_type,dd.expires_at
  FROM public.driver_documents dd
  WHERE dd.review_status='approved' AND dd.expires_at IS NOT NULL
    AND dd.expires_at <= (now() AT TIME ZONE 'Asia/Kolkata')::date + 7
    AND EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=dd.driver_id)
 LOOP
  k:=CASE WHEN d.expires_at < (now() AT TIME ZONE 'Asia/Kolkata')::date THEN 'expired'
          WHEN d.expires_at <= (now() AT TIME ZONE 'Asia/Kolkata')::date + 7 THEN 'seven_day'
          ELSE NULL END;
  IF k IS NULL THEN CONTINUE; END IF;
  title_text:=CASE WHEN k='seven_day' THEN 'Document 7 दिन में Expire होगा' ELSE 'Document Expire हो गया — Booking बंद' END;
  body_text:=CASE WHEN k='seven_day'
    THEN format('आपका %s document %s को expire होगा। कृपया समय रहते renew करके नया document upload करें।',d.document_type,d.expires_at)
    ELSE format('आपका %s document %s को expire हो गया है। नया document upload और Admin approval होने तक आपकी booking सुविधा बंद रहेगी।',d.document_type,d.expires_at) END;
  INSERT INTO public.driver_document_expiry_alert_log(document_id,driver_id,alert_kind,alert_day)
  VALUES(d.id,d.driver_id,k,(now() AT TIME ZONE 'Asia/Kolkata')::date)
  ON CONFLICT(document_id,alert_kind) DO NOTHING;
  IF FOUND THEN
    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
    VALUES(d.driver_id,title_text,body_text,'driver_document',d.id,
      jsonb_build_object('document_type',d.document_type,'expires_at',d.expires_at,'alert_kind',k));
    n:=n+1;
  END IF;
 END LOOP;
 RETURN n;
END $$;
REVOKE ALL ON FUNCTION public.process_driver_document_expiry_alerts() FROM PUBLIC,anon,authenticated;
-- Schedule daily at 03:30 UTC (09:00 IST). Job is replaced idempotently.
DO $$
BEGIN
 IF EXISTS (SELECT 1 FROM cron.job WHERE jobname='driver-document-expiry-alerts') THEN
   PERFORM cron.unschedule('driver-document-expiry-alerts');
 END IF;
 PERFORM cron.schedule('driver-document-expiry-alerts','30 3 * * *',
   'select public.process_driver_document_expiry_alerts();');
END $$;

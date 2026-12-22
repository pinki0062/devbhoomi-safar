-- Permanently retire the separate Tour Operator partner workflow.
-- Staged on the feature branch only; NOT applied to live Supabase.

DO $$
DECLARE fn record;
BEGIN
  FOR fn IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname IN (
        'admin_list_pending_tour_operator_profiles',
        'admin_list_tour_operator_documents',
        'admin_set_tour_operator_status',
        'admin_set_tour_operator_document_status'
      )
  LOOP
    EXECUTE 'DROP FUNCTION IF EXISTS ' || fn.signature || ' CASCADE';
  END LOOP;
END $$;

DELETE FROM storage.objects WHERE bucket_id = 'tour-operator-documents';
DELETE FROM storage.buckets WHERE id = 'tour-operator-documents';

DROP TABLE IF EXISTS public.tour_operator_documents CASCADE;
DROP TABLE IF EXISTS public.tour_operator_profiles CASCADE;

-- Remove only the retired role mapping; preserve auth users and general profiles.
DO $$
BEGIN
  IF to_regclass('public.user_roles') IS NOT NULL THEN
    DELETE FROM public.user_roles WHERE role::text = 'tour_operator';
  END IF;
END $$;

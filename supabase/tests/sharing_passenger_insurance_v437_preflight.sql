-- v437 source/database preflight. Run only against a disposable test database after applying migrations.
-- This is a schema/security preflight, not a substitute for insurer sandbox and end-to-end tests.
DO $test$
DECLARE
  v_def text;
BEGIN
  IF to_regclass('public.sharing_booking_passengers') IS NULL
     OR to_regclass('public.sharing_passenger_insurance') IS NULL THEN
    RAISE EXCEPTION 'v437 passenger / insurance tables are missing';
  END IF;
  IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.sharing_booking_passengers'::regclass)
     OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='public.sharing_passenger_insurance'::regclass) THEN
    RAISE EXCEPTION 'Passenger and insurance tables must have RLS enabled';
  END IF;
  IF has_table_privilege('authenticated','public.sharing_booking_passengers','SELECT')
     OR has_table_privilege('authenticated','public.sharing_booking_passengers','INSERT')
     OR has_table_privilege('authenticated','public.sharing_passenger_insurance','SELECT')
     OR has_table_privilege('authenticated','public.sharing_passenger_insurance','UPDATE') THEN
    RAISE EXCEPTION 'Direct authenticated table access must remain revoked';
  END IF;
  IF NOT has_function_privilege('authenticated',
       'public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)','EXECUTE')
     OR has_function_privilege('anon',
       'public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'Atomic booking RPC grants are incorrect';
  END IF;
  SELECT pg_get_functiondef('public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)'::regprocedure) INTO v_def;
  IF position('book_sharing_seat_numbers' in v_def)=0
     OR position('sharing_booking_passengers' in v_def)=0
     OR position('sharing_passenger_insurance' in v_def)=0 THEN
    RAISE EXCEPTION 'Atomic booking RPC is missing a required transaction step';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname='trg_sync_sharing_passenger_insurance_booking_status' AND NOT tgisinternal) THEN
    RAISE EXCEPTION 'Booking cancellation insurance sync trigger is missing';
  END IF;
  IF NOT has_function_privilege('authenticated','public.admin_list_sharing_passenger_insurance()','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_sharing_passenger_insurance()','EXECUTE') THEN
    RAISE EXCEPTION 'Admin passenger manifest RPC grants are incorrect';
  END IF;
  IF EXISTS (SELECT 1 FROM public.sharing_passenger_insurance
    WHERE status='issued' AND (nullif(trim(policy_reference),'') IS NULL OR issued_at IS NULL OR nullif(trim(provider_request_id),'') IS NULL)) THEN
    RAISE EXCEPTION 'An issued insurance row lacks insurer reference evidence';
  END IF;
END
$test$;

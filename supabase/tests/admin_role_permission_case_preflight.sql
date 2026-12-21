-- Read-only preflight for Admin Owner/Operator role normalization.
-- Run only against an isolated database after applying the Admin migrations.
-- This test never changes data or schema.

DO $preflight$
DECLARE
  v_def text;
  v_compact text;
BEGIN
  IF to_regclass('public.admin_accounts') IS NULL THEN
    RAISE EXCEPTION 'BASE_SCHEMA_FAILED: public.admin_accounts is missing';
  END IF;

  IF to_regprocedure('private.admin_has_permission(text)') IS NULL THEN
    RAISE EXCEPTION 'FUNCTION_FAILED: private.admin_has_permission(text) is missing';
  END IF;
  SELECT pg_get_functiondef('private.admin_has_permission(text)'::regprocedure) INTO v_def;
  IF position('lower(aa.admin_level::text)' in lower(v_def)) = 0
     OR position('''owner''' in lower(v_def)) = 0
     OR position('''operator''' in lower(v_def)) = 0 THEN
    RAISE EXCEPTION 'ROLE_CASE_FAILED: permission helper does not normalize Owner/Operator role casing';
  END IF;

  IF to_regprocedure('public.get_my_admin_access()') IS NULL
     OR to_regprocedure('public.owner_list_operator_accounts()') IS NULL
     OR to_regprocedure('public.owner_upsert_operator(uuid,jsonb,boolean)') IS NULL
     OR to_regprocedure('public.owner_set_operator_active(uuid,boolean)') IS NULL THEN
    RAISE EXCEPTION 'RPC_FAILED: one or more Admin Operator UI RPCs are missing';
  END IF;

  SELECT pg_get_functiondef('public.get_my_admin_access()'::regprocedure) INTO v_def;
  IF position('lower(aa.admin_level::text)' in lower(v_def)) = 0 THEN
    RAISE EXCEPTION 'ACCESS_CASE_FAILED: get_my_admin_access does not normalize role casing';
  END IF;

  SELECT pg_get_functiondef('public.owner_upsert_operator(uuid,jsonb,boolean)'::regprocedure) INTO v_def;
  v_compact := regexp_replace(lower(v_def), '\\s+', '', 'g');
  IF position('values(p_operator_id,''operator''' in v_compact) = 0
     OR position('setadmin_level=''operator''' in v_compact) = 0 THEN
    RAISE EXCEPTION 'WRITE_CASE_FAILED: Owner Operator RPC does not store canonical lowercase role';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'private.admin_has_permission(text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.owner_upsert_operator(uuid,jsonb,boolean)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.owner_set_operator_active(uuid,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'GRANT_FAILED: authenticated execution grant missing';
  END IF;

  IF has_function_privilege('anon',
       'private.admin_has_permission(text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.owner_upsert_operator(uuid,jsonb,boolean)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.owner_set_operator_active(uuid,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'SECURITY_FAILED: anon has an unexpected Admin permission RPC grant';
  END IF;

  RAISE NOTICE 'PASS: Admin role normalization, Owner Operator RPC signatures and grants verified.';
END
$preflight$;

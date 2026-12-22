-- Read-only preflight for Admin Owner/Operator role normalization.
-- Run only against an isolated database after applying the Admin migrations.
-- This test never changes data or schema.

DO $preflight$
DECLARE
  v_def text;
  v_compact text;
  v_owner_helper text;
  v_table text;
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
  v_compact := regexp_replace(lower(v_def), '\s+', '', 'g');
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


  -- Owner-only subscription RPCs still rely on this shared helper.
  IF to_regprocedure('public.is_devboomi_owner()') IS NULL THEN
    RAISE EXCEPTION 'OWNER_HELPER_FAILED: public.is_devboomi_owner() is missing';
  END IF;
  SELECT pg_get_functiondef('public.is_devboomi_owner()'::regprocedure)
    INTO v_owner_helper;
  IF position('lower(' in lower(v_owner_helper)) = 0
     OR position('admin_level' in lower(v_owner_helper)) = 0
     OR position('active' in lower(v_owner_helper)) = 0 THEN
    RAISE EXCEPTION 'OWNER_HELPER_CASE_FAILED: shared Owner helper must check active status and normalize admin role casing';
  END IF;

  -- The legacy Driver subscription review workflow must have its backing
  -- tables before the Admin RPCs can be considered compatible.
  FOREACH v_table IN ARRAY ARRAY[
    'subscription_payments','subscription_plans',
    'driver_subscriptions','subscription_events'
  ] LOOP
    IF to_regclass('public.' || v_table) IS NULL THEN
      RAISE EXCEPTION 'DRIVER_SUBSCRIPTION_SCHEMA_FAILED: public.% is missing', v_table;
    END IF;
  END LOOP;
  IF to_regprocedure('public.admin_list_driver_subscription_payments()') IS NULL
     OR to_regprocedure('public.admin_review_driver_subscription_payment(uuid,text,text)') IS NULL
     OR to_regprocedure('public.admin_start_driver_subscription_trial(uuid)') IS NULL THEN
    RAISE EXCEPTION 'DRIVER_SUBSCRIPTION_RPC_FAILED: one or more Driver subscription Admin RPCs are missing';
  END IF;

  IF to_regprocedure('public.admin_get_partner_subscription_settings()') IS NULL
     OR to_regprocedure('public.admin_set_partner_subscription_enabled(boolean)') IS NULL
     OR to_regprocedure('public.admin_list_partner_subscriptions()') IS NULL
     OR to_regprocedure('public.admin_upsert_partner_subscription_plan(text,text,text,integer,numeric,integer,boolean,jsonb)') IS NULL
     OR to_regprocedure('public.admin_start_partner_subscription_trial(uuid,text)') IS NULL
     OR to_regprocedure('public.admin_activate_partner_subscription(uuid,text,text,text)') IS NULL THEN
    RAISE EXCEPTION 'PARTNER_SUBSCRIPTION_RPC_FAILED: one or more Partner subscription Admin RPCs are missing';
  END IF;


  -- Additional Admin module RPC contracts and backing tables.
  IF to_regprocedure('public.admin_set_driver_status(uuid,text,text)') IS NULL
     OR to_regprocedure('public.admin_set_hotel_status(uuid,text,text)') IS NULL THEN
    RAISE EXCEPTION 'APPROVAL_RPC_FAILED: review-note Driver/Hotel status RPC signatures are missing';
  END IF;

  IF to_regprocedure('public.admin_list_char_dham_eligible_drivers()') IS NULL
     OR to_regprocedure('public.admin_list_parcel_otp_status()') IS NULL
     OR to_regprocedure('public.admin_owner_set_service_area_boundary(uuid,jsonb)') IS NULL
     OR to_regprocedure('public.admin_list_vehicle_management()') IS NULL THEN
    RAISE EXCEPTION 'ADMIN_MODULE_RPC_FAILED: Char Dham, Parcel OTP, Service Area or Vehicle RPC is missing';
  END IF;

  FOREACH v_table IN ARRAY ARRAY[
    'driver_profiles','driver_documents','vehicles','hotels','hotel_documents',
    'hotel_images','hotel_rooms','room_inventory','notifications',
    'parcel_otp_challenges','service_areas'
  ] LOOP
    IF to_regclass('public.' || v_table) IS NULL THEN
      RAISE EXCEPTION 'ADMIN_MODULE_SCHEMA_FAILED: public.% is missing', v_table;
    END IF;
  END LOOP;

  IF to_regprocedure('public.service_area_polygon_is_valid(jsonb)') IS NULL THEN
    RAISE EXCEPTION 'SERVICE_AREA_VALIDATOR_FAILED: GeoJSON Polygon validator is missing';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'public.admin_set_driver_status(uuid,text,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_set_hotel_status(uuid,text,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_char_dham_eligible_drivers()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_parcel_otp_status()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_owner_set_service_area_boundary(uuid,jsonb)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_vehicle_management()', 'EXECUTE') THEN
    RAISE EXCEPTION 'ADMIN_MODULE_GRANT_FAILED: authenticated RPC grant missing';
  END IF;

  IF has_function_privilege('anon',
       'public.admin_set_driver_status(uuid,text,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_set_hotel_status(uuid,text,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_char_dham_eligible_drivers()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_parcel_otp_status()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_owner_set_service_area_boundary(uuid,jsonb)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_vehicle_management()', 'EXECUTE') THEN
    RAISE EXCEPTION 'ADMIN_MODULE_SECURITY_FAILED: anon has an unexpected Admin RPC grant';
  END IF;


  -- Advertisement UI sends p_placement; require the matching eight-argument
  -- RPC and the three placements consumed by the Customer home feed.
  IF to_regclass('public.ads') IS NULL
     OR to_regprocedure('public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text)') IS NULL
     OR to_regprocedure('public.admin_list_ads()') IS NULL
     OR to_regprocedure('public.admin_set_ad_status(uuid,text,boolean)') IS NULL THEN
    RAISE EXCEPTION 'ADVERTISEMENT_RPC_FAILED: Admin advertisement RPC contract is incomplete';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='ads' AND column_name='placement'
  ) THEN
    RAISE EXCEPTION 'ADVERTISEMENT_PLACEMENT_FAILED: public.ads.placement is missing';
  END IF;

  SELECT pg_get_functiondef(
    'public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text)'::regprocedure
  ) INTO v_def;
  IF position('placement' in lower(v_def)) = 0
     OR position('devbhoomi_ticker' in lower(v_def)) = 0
     OR position('partner_ticker' in lower(v_def)) = 0 THEN
    RAISE EXCEPTION 'ADVERTISEMENT_PLACEMENT_FAILED: save RPC does not persist all supported placement values';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'ADVERTISEMENT_SECURITY_FAILED: save RPC grants are not restricted to authenticated Admin checks';
  END IF;


  -- Finance, Reports, Dashboard and Owner-only Audit/Gateway contracts.
  IF to_regprocedure('public.admin_get_dashboard_summary()') IS NULL
     OR to_regprocedure('public.admin_list_taxi_finance_report()') IS NULL
     OR to_regprocedure('public.owner_list_audit_logs(integer)') IS NULL
     OR to_regprocedure('public.admin_get_payment_gateway_settings()') IS NULL
     OR to_regprocedure('public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text)') IS NULL
     OR to_regprocedure('public.admin_list_payment_transactions(integer,integer)') IS NULL THEN
    RAISE EXCEPTION 'FINANCE_REPORT_RPC_FAILED: Dashboard, Reports, Audit or Payment Gateway RPC contract is incomplete';
  END IF;

  IF to_regclass('public.payments') IS NULL
     OR to_regclass('public.payment_gateway_settings') IS NULL
     OR to_regclass('public.payment_transactions') IS NULL THEN
    RAISE EXCEPTION 'FINANCE_SCHEMA_FAILED: payment reporting or gateway backing tables are missing';
  END IF;

  -- Partner finance RPCs are part of the Admin Financial Management screen.
  IF to_regprocedure('public.admin_get_partner_financial_summary()') IS NULL
     OR NOT EXISTS (
       SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
       WHERE n.nspname='public' AND p.proname='admin_get_partner_financial_ledger' AND p.pronargs=4
     )
     OR NOT EXISTS (
       SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
       WHERE n.nspname='public' AND p.proname='admin_apply_partner_penalty' AND p.pronargs=5
     ) THEN
    RAISE EXCEPTION 'PARTNER_FINANCE_RPC_FAILED: summary, ledger or penalty RPC is missing or has an incompatible argument count';
  END IF;

  SELECT pg_get_functiondef('public.admin_get_dashboard_summary()'::regprocedure) INTO v_def;
  v_compact := lower(v_def);
  IF position('v_booking_access' in v_compact)=0
     OR position('v_driver_access' in v_compact)=0
     OR position('v_hotel_access' in v_compact)=0
     OR position('v_complaint_access' in v_compact)=0
     OR position('v_finance_access' in v_compact)=0
     OR position('v_reports_access' in v_compact)=0 THEN
    RAISE EXCEPTION 'DASHBOARD_PERMISSION_FAILED: dashboard metrics are not separately permission-gated';
  END IF;

  -- Dashboard and Reports are permission-scoped; Audit and Gateway are Owner-only.
  IF NOT has_function_privilege('authenticated',
       'public.admin_get_dashboard_summary()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_get_dashboard_summary()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_taxi_finance_report()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_taxi_finance_report()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.owner_list_audit_logs(integer)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.owner_list_audit_logs(integer)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_get_payment_gateway_settings()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_get_payment_gateway_settings()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_payment_transactions(integer,integer)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_payment_transactions(integer,integer)', 'EXECUTE') THEN
    RAISE EXCEPTION 'FINANCE_REPORT_GRANT_FAILED: authenticated/anon RPC grants are not aligned';
  END IF;

  -- The Owner audit reader must retain its server-side Owner guard.
  SELECT pg_get_functiondef('public.owner_list_audit_logs(integer)'::regprocedure) INTO v_def;
  IF position('is_devboomi_owner' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'AUDIT_OWNER_GUARD_FAILED: Audit Log RPC is missing its Owner authorization check';
  END IF;

  -- Audit rows are visible only through the Owner-guarded reader. No API role
  -- may insert, update, delete or truncate the history table directly.
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c
    WHERE c.oid='public.audit_logs'::regclass AND c.relrowsecurity=true
  ) THEN
    RAISE EXCEPTION 'AUDIT_RLS_FAILED: audit_logs must have Row Level Security enabled';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='audit_logs'
      AND policyname='Devboomi owner views audit logs'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%is_devboomi_owner%'
  ) THEN
    RAISE EXCEPTION 'AUDIT_POLICY_FAILED: Owner-only SELECT policy is missing';
  END IF;
  IF has_table_privilege('anon','public.audit_logs','SELECT')
     OR has_table_privilege('anon','public.audit_logs','INSERT')
     OR has_table_privilege('authenticated','public.audit_logs','INSERT')
     OR has_table_privilege('authenticated','public.audit_logs','UPDATE')
     OR has_table_privilege('authenticated','public.audit_logs','DELETE')
     OR has_table_privilege('authenticated','public.audit_logs','TRUNCATE')
     OR has_table_privilege('service_role','public.audit_logs','INSERT')
     OR has_table_privilege('service_role','public.audit_logs','UPDATE')
     OR has_table_privilege('service_role','public.audit_logs','DELETE')
     OR has_table_privilege('service_role','public.audit_logs','TRUNCATE') THEN
    RAISE EXCEPTION 'AUDIT_TABLE_PRIVILEGE_FAILED: direct API/service-role write or truncate privilege remains';
  END IF;
  IF NOT has_table_privilege('authenticated','public.audit_logs','SELECT') THEN
    RAISE EXCEPTION 'AUDIT_READ_GRANT_FAILED: authenticated SELECT grant missing for Owner-guarded reader';
  END IF;

  -- Partner finance RPCs must not be exposed to anonymous sessions.
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname IN ('admin_get_partner_financial_summary','admin_get_partner_financial_ledger','admin_apply_partner_penalty')
      AND has_function_privilege('anon',p.oid,'EXECUTE')
  ) THEN
    RAISE EXCEPTION 'PARTNER_FINANCE_SECURITY_FAILED: anon has an unexpected Partner Finance RPC grant';
  END IF;


  SELECT pg_get_functiondef('public.admin_list_taxi_finance_report()'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('reports' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'REPORTS_PERMISSION_FAILED: Taxi Finance Report RPC is missing its Reports permission guard';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'public.admin_get_partner_financial_summary()', 'EXECUTE')
     OR EXISTS (
       SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
       WHERE n.nspname='public'
         AND p.proname IN ('admin_get_partner_financial_ledger','admin_apply_partner_penalty')
         AND NOT has_function_privilege('authenticated',p.oid,'EXECUTE')
     ) THEN
    RAISE EXCEPTION 'PARTNER_FINANCE_GRANT_FAILED: authenticated Partner Finance RPC grant is missing';
  END IF;


  -- Complaints UI uses these exact RPC signatures. Both RPCs must enforce
  -- the complaints permission in the database, not only in App.js.
  IF to_regprocedure('public.admin_list_complaints()') IS NULL
     OR to_regprocedure('public.admin_update_complaint_status(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'COMPLAINT_RPC_FAILED: list or status-update RPC signature is missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_list_complaints()'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('complaints' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'COMPLAINT_LIST_PERMISSION_FAILED: complaint list RPC is missing its server-side permission guard';
  END IF;

  SELECT pg_get_functiondef('public.admin_update_complaint_status(uuid,text)'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('complaints' in lower(v_def))=0
     OR position('in_progress' in lower(v_def))=0
     OR position('resolved' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'COMPLAINT_UPDATE_PERMISSION_FAILED: complaint update RPC guard or supported statuses are missing';
  END IF;

  -- Backend.saveAdminServiceArea sends all six named parameters, including
  -- p_area_type. Reject the older five-argument RPC contract.
  IF to_regprocedure('public.admin_save_service_area(uuid,text,text,boolean,boolean,text)') IS NULL
     OR to_regprocedure('public.admin_list_service_areas()') IS NULL
     OR to_regprocedure('public.admin_owner_set_service_area_boundary(uuid,jsonb)') IS NULL THEN
    RAISE EXCEPTION 'SERVICE_AREA_RPC_FAILED: six-argument save, list or polygon boundary RPC is missing';
  END IF;

  IF to_regprocedure('public.admin_save_service_area(uuid,text,text,boolean,boolean)') IS NOT NULL THEN
    RAISE EXCEPTION 'SERVICE_AREA_LEGACY_OVERLOAD_FAILED: obsolete five-argument save RPC remains exposed';
  END IF;

  SELECT pg_get_functiondef(
    'public.admin_save_service_area(uuid,text,text,boolean,boolean,text)'::regprocedure
  ) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('service_area_management' in lower(v_def))=0
     OR position('area_type' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SERVICE_AREA_SAVE_PERMISSION_FAILED: save RPC is missing permission guard or terrain persistence';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'public.admin_list_complaints()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_update_complaint_status(uuid,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_save_service_area(uuid,text,text,boolean,boolean,text)', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_service_areas()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_complaints()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_update_complaint_status(uuid,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_save_service_area(uuid,text,text,boolean,boolean,text)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_service_areas()', 'EXECUTE') THEN
    RAISE EXCEPTION 'COMPLAINT_SERVICE_AREA_GRANT_FAILED: authenticated/anon RPC grants are not aligned';
  END IF;

  -- Driver and Hotel approval actions require the exact permission checks
  -- and must retain their review-note and approval-readiness safeguards.
  SELECT pg_get_functiondef('public.admin_set_driver_status(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('driver_verification' in lower(v_def))=0
     OR position('review_note' in lower(v_def))=0
     OR position('approved_vehicle' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'DRIVER_APPROVAL_GUARD_FAILED: Driver approval permission, review note or approved-vehicle gate is missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_set_hotel_status(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('hotel_verification' in lower(v_def))=0
     OR position('review_note' in lower(v_def))=0
     OR position('security_deposit_required' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_APPROVAL_GUARD_FAILED: Hotel approval permission, review note or no-deposit rule is missing';
  END IF;


  -- App.js currently reads pending Driver/Hotel rows directly from the
  -- tables. Confirm their SELECT RLS policies are permission-scoped.
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='driver_profiles'
      AND cmd='SELECT'
      AND lower(coalesce(qual,'')) LIKE '%admin_has_permission%'
      AND lower(coalesce(qual,'')) LIKE '%driver_verification%'
  ) THEN
    RAISE EXCEPTION 'DRIVER_PENDING_RLS_FAILED: driver_profiles SELECT policy is not scoped to driver_verification';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='hotels'
      AND cmd='SELECT'
      AND lower(coalesce(qual,'')) LIKE '%admin_has_permission%'
      AND lower(coalesce(qual,'')) LIKE '%hotel_verification%'
  ) THEN
    RAISE EXCEPTION 'HOTEL_PENDING_RLS_FAILED: hotels SELECT policy is not scoped to hotel_verification';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public'
      AND tablename IN ('driver_profiles','hotels')
      AND cmd='SELECT'
      AND lower(policyname)='devboomi active admins view all'
  ) THEN
    RAISE EXCEPTION 'LEGACY_ADMIN_RLS_FAILED: broad legacy Admin SELECT policy remains on Driver/Hotel tables';
  END IF;

  -- Full management lists and approval checklist are SECURITY DEFINER RPCs;
  -- assert their exact signatures, server-side permission gates and grants.
  IF to_regprocedure('public.admin_list_driver_management()') IS NULL
     OR to_regprocedure('public.admin_list_hotel_management()') IS NULL
     OR to_regprocedure('public.admin_get_driver_approval_checklist(uuid)') IS NULL THEN
    RAISE EXCEPTION 'PARTNER_LIST_RPC_FAILED: Driver/Hotel management or Driver checklist RPC is missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_list_driver_management()'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('driver_verification' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'DRIVER_LIST_PERMISSION_FAILED: Driver management list lacks its permission guard';
  END IF;

  SELECT pg_get_functiondef('public.admin_list_hotel_management()'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('hotel_verification' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_LIST_PERMISSION_FAILED: Hotel management list lacks its permission guard';
  END IF;

  SELECT pg_get_functiondef('public.admin_get_driver_approval_checklist(uuid)'::regprocedure) INTO v_def;
  IF position('admin_has_permission' in lower(v_def))=0
     OR position('driver_verification' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'DRIVER_CHECKLIST_PERMISSION_FAILED: Driver approval checklist lacks its permission guard';
  END IF;

  IF NOT has_function_privilege('authenticated',
       'public.admin_list_driver_management()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_list_hotel_management()', 'EXECUTE')
     OR NOT has_function_privilege('authenticated',
       'public.admin_get_driver_approval_checklist(uuid)', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_driver_management()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_list_hotel_management()', 'EXECUTE')
     OR has_function_privilege('anon',
       'public.admin_get_driver_approval_checklist(uuid)', 'EXECUTE') THEN
    RAISE EXCEPTION 'PARTNER_LIST_GRANT_FAILED: Driver/Hotel RPC grants are not restricted to authenticated';
  END IF;


  -- Driver document review must expose the three-argument contract used by
  -- Backend.js, including the rejection note.
  IF to_regprocedure('public.admin_review_driver_document(uuid,text,text)') IS NULL
     OR to_regprocedure('public.admin_review_driver_document(uuid,text)') IS NOT NULL THEN
    RAISE EXCEPTION 'DRIVER_DOCUMENT_RPC_FAILED: three-argument review-note contract is missing or legacy overload remains';
  END IF;
  SELECT pg_get_functiondef('public.admin_review_driver_document(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('driver_verification' in lower(v_def))=0
     OR position('review_note' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'DRIVER_DOCUMENT_GUARD_FAILED: document review permission or rejection note persistence is missing';
  END IF;

  -- Hotel photos and documents are different Operator permissions. All four
  -- media RPCs must use the corresponding permission server-side.
  IF to_regprocedure('public.admin_list_pending_hotel_images()') IS NULL
     OR to_regprocedure('public.admin_set_hotel_image_status(uuid,text)') IS NULL
     OR to_regprocedure('public.admin_list_pending_hotel_documents()') IS NULL
     OR to_regprocedure('public.admin_set_hotel_document_status(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'HOTEL_MEDIA_RPC_FAILED: one or more Hotel media review RPCs are missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_list_pending_hotel_images()'::regprocedure) INTO v_def;
  IF position('hotel_media_review' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_IMAGE_LIST_PERMISSION_FAILED: image list is not guarded by hotel_media_review';
  END IF;
  SELECT pg_get_functiondef('public.admin_set_hotel_image_status(uuid,text)'::regprocedure) INTO v_def;
  IF position('hotel_media_review' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_IMAGE_UPDATE_PERMISSION_FAILED: image update permission or audit logging is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_pending_hotel_documents()'::regprocedure) INTO v_def;
  IF position('hotel_verification' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_DOCUMENT_LIST_PERMISSION_FAILED: document list is not guarded by hotel_verification';
  END IF;
  SELECT pg_get_functiondef('public.admin_set_hotel_document_status(uuid,text)'::regprocedure) INTO v_def;
  IF position('hotel_verification' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'HOTEL_DOCUMENT_UPDATE_PERMISSION_FAILED: document update permission or audit logging is missing';
  END IF;

  IF NOT has_function_privilege('authenticated','public.admin_list_pending_hotel_images()','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_set_hotel_image_status(uuid,text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_list_pending_hotel_documents()','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_set_hotel_document_status(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_pending_hotel_images()','EXECUTE')
     OR has_function_privilege('anon','public.admin_set_hotel_image_status(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_pending_hotel_documents()','EXECUTE')
     OR has_function_privilege('anon','public.admin_set_hotel_document_status(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'HOTEL_MEDIA_GRANT_FAILED: Hotel media RPC grants are not restricted to authenticated';
  END IF;


  -- Private Storage access: Driver documents are owner-readable and Admin
  -- readable only with driver_verification. Hotel media uses separate
  -- hotel_media_review and hotel_verification permissions.
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='Drivers upload own private documents'
      AND cmd='INSERT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(with_check,'') LIKE '%driver-documents%'
      AND coalesce(with_check,'') LIKE '%auth.uid()%'
  ) THEN
    RAISE EXCEPTION 'DRIVER_STORAGE_UPLOAD_POLICY_FAILED: own-driver private document upload policy missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='Drivers read own private documents'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%driver-documents%'
      AND coalesce(qual,'') LIKE '%driver_verification%'
      AND coalesce(qual,'') LIKE '%auth.uid()%'
  ) THEN
    RAISE EXCEPTION 'DRIVER_STORAGE_READ_POLICY_FAILED: own-driver/Admin-scoped private document read policy missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='Scoped admins view hotel image files'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%hotel-images%'
      AND coalesce(qual,'') LIKE '%hotel_media_review%'
  ) THEN
    RAISE EXCEPTION 'HOTEL_IMAGE_STORAGE_POLICY_FAILED: hotel image storage is not scoped to media review permission';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='storage' AND tablename='objects'
      AND policyname='Scoped admins view hotel document files'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%hotel-documents%'
      AND coalesce(qual,'') LIKE '%hotel_verification%'
  ) THEN
    RAISE EXCEPTION 'HOTEL_DOCUMENT_STORAGE_POLICY_FAILED: hotel document storage is not scoped to hotel verification permission';
  END IF;


  -- Booking monitor RPCs must use booking_management on the server.
  IF to_regprocedure('public.admin_list_taxi_bookings()') IS NULL
     OR to_regprocedure('public.admin_list_sharing_taxi_bookings()') IS NULL THEN
    RAISE EXCEPTION 'BOOKING_MONITOR_RPC_FAILED: Taxi or Sharing Admin list RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_taxi_bookings()'::regprocedure) INTO v_def;
  IF position('booking_management' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'TAXI_BOOKING_PERMISSION_FAILED: Taxi booking monitor lacks booking_management guard';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_sharing_taxi_bookings()'::regprocedure) INTO v_def;
  IF position('booking_management' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SHARING_BOOKING_PERMISSION_FAILED: Sharing booking monitor lacks booking_management guard';
  END IF;
  IF NOT has_function_privilege('authenticated','public.admin_list_taxi_bookings()','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_list_sharing_taxi_bookings()','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_taxi_bookings()','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_sharing_taxi_bookings()','EXECUTE') THEN
    RAISE EXCEPTION 'BOOKING_MONITOR_GRANT_FAILED: booking monitor RPC grants are not restricted to authenticated';
  END IF;

  -- Complaint workflow RPCs are separate from booking monitoring.
  IF to_regprocedure('public.admin_list_complaints()') IS NULL
     OR to_regprocedure('public.admin_update_complaint_status(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'COMPLAINT_RPC_FAILED: complaint list or status RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_complaints()'::regprocedure) INTO v_def;
  IF position('complaints' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'COMPLAINT_LIST_PERMISSION_FAILED: complaint list lacks complaints permission guard';
  END IF;
  SELECT pg_get_functiondef('public.admin_update_complaint_status(uuid,text)'::regprocedure) INTO v_def;
  IF position('complaints' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'COMPLAINT_UPDATE_PERMISSION_FAILED: complaint update lacks permission guard or audit logging';
  END IF;

  -- Customer profile search is Reports-scoped; account status changes are
  -- Owner-only. Both are called through Backend.js with these exact signatures.
  IF to_regprocedure('public.admin_list_customer_profiles(text,integer)') IS NULL
     OR to_regprocedure('public.admin_set_customer_account_status(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'CUSTOMER_ACCOUNT_RPC_FAILED: customer list or account status RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_customer_profiles(text,integer)'::regprocedure) INTO v_def;
  IF position('reports' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'CUSTOMER_LIST_PERMISSION_FAILED: customer list lacks reports permission guard';
  END IF;
  SELECT pg_get_functiondef('public.admin_set_customer_account_status(uuid,text)'::regprocedure) INTO v_def;
  IF position('is_devboomi_owner' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'CUSTOMER_STATUS_OWNER_GUARD_FAILED: account status change must be Owner-only and audited';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='profiles'
      AND policyname='Devboomi admins with reports permission view profiles'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%reports%'
  ) THEN
    RAISE EXCEPTION 'CUSTOMER_PROFILE_RLS_FAILED: Reports-scoped profile SELECT policy missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='public.profiles'::regclass
      AND tgname='profiles_guard_account_status_change'
      AND NOT tgisinternal
  ) THEN
    RAISE EXCEPTION 'CUSTOMER_STATUS_TRIGGER_FAILED: Owner-only profile account status trigger missing';
  END IF;

  IF NOT has_function_privilege('authenticated','public.admin_list_customer_profiles(text,integer)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_set_customer_account_status(uuid,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_customer_profiles(text,integer)','EXECUTE')
     OR has_function_privilege('anon','public.admin_set_customer_account_status(uuid,text)','EXECUTE') THEN
    RAISE EXCEPTION 'CUSTOMER_ACCOUNT_GRANT_FAILED: customer RPC grants are not restricted to authenticated';
  END IF;


  -- Dashboard metrics are independently gated by each Operator permission.
  IF to_regprocedure('public.admin_get_dashboard_summary()') IS NULL THEN
    RAISE EXCEPTION 'DASHBOARD_RPC_FAILED: Admin dashboard summary RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_get_dashboard_summary()'::regprocedure) INTO v_def;
  IF position('v_booking_access' in lower(v_def))=0
     OR position('v_driver_access' in lower(v_def))=0
     OR position('v_hotel_access' in lower(v_def))=0
     OR position('v_complaint_access' in lower(v_def))=0
     OR position('v_finance_access' in lower(v_def))=0
     OR position('v_reports_access' in lower(v_def))=0
     OR position('v_tour_access' in lower(v_def))=0
     OR position('case when v_booking_access' in lower(v_def))=0
     OR position('case when v_driver_access' in lower(v_def))=0
     OR position('case when v_hotel_access' in lower(v_def))=0
     OR position('case when v_complaint_access' in lower(v_def))=0
     OR position('case when v_finance_access' in lower(v_def))=0
     OR position('case when v_reports_access' in lower(v_def))=0
     OR position('is_devboomi_owner()' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'DASHBOARD_PERMISSION_SCOPE_FAILED: dashboard metric sections are not independently permission-scoped or recent activity is not Owner-only';
  END IF;
  IF NOT has_function_privilege('authenticated','public.admin_get_dashboard_summary()','EXECUTE')
     OR has_function_privilege('anon','public.admin_get_dashboard_summary()','EXECUTE') THEN
    RAISE EXCEPTION 'DASHBOARD_GRANT_FAILED: dashboard RPC grants are not restricted to authenticated';
  END IF;

  -- SOS contract is checked only as the branch's proposed schema/workflow.
  -- This does not assert that the table is already present in Production.
  IF to_regclass('public.sos_incidents') IS NULL
     OR to_regprocedure('public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)') IS NULL
     OR to_regprocedure('public.admin_list_sos_incidents(integer)') IS NULL
     OR to_regprocedure('public.admin_update_sos_incident(uuid,text,text)') IS NULL
     OR to_regprocedure('public.admin_get_sos_incident_summary()') IS NULL THEN
    RAISE EXCEPTION 'SOS_BRANCH_CONTRACT_FAILED: proposed SOS table or one of its customer/Admin RPCs is missing';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname='public' AND tablename='sos_incidents'
      AND policyname='sos_incidents_customer_read_own'
      AND cmd='SELECT' AND roles @> ARRAY['authenticated']::name[]
      AND coalesce(qual,'') LIKE '%customer_id%'
      AND coalesce(qual,'') LIKE '%auth.uid%'
  ) THEN
    RAISE EXCEPTION 'SOS_CUSTOMER_RLS_FAILED: customer-own SOS read policy missing';
  END IF;
  SELECT pg_get_functiondef('public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)'::regprocedure) INTO v_def;
  IF position('auth.uid()' in lower(v_def))=0
     OR position('customer_id' in lower(v_def))=0
     OR position('pg_advisory_xact_lock' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SOS_CUSTOMER_CREATE_GUARD_FAILED: SOS creation lacks authenticated ownership or duplicate-request protection';
  END IF;
  SELECT pg_get_functiondef('public.admin_list_sos_incidents(integer)'::regprocedure) INTO v_def;
  IF position('complaints' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SOS_LIST_PERMISSION_FAILED: SOS list lacks Safety permission guard';
  END IF;
  SELECT pg_get_functiondef('public.admin_update_sos_incident(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('complaints' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0
     OR position('invalid sos status transition' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SOS_UPDATE_GUARD_FAILED: SOS update lacks permission, transition validation or audit logging';
  END IF;
  SELECT pg_get_functiondef('public.admin_get_sos_incident_summary()'::regprocedure) INTO v_def;
  IF position('complaints' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SOS_SUMMARY_PERMISSION_FAILED: SOS summary lacks Safety permission guard';
  END IF;
  IF NOT has_function_privilege('authenticated','public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_list_sos_incidents(integer)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_update_sos_incident(uuid,text,text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_get_sos_incident_summary()','EXECUTE')
     OR has_function_privilege('anon','public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_list_sos_incidents(integer)','EXECUTE')
     OR has_function_privilege('anon','public.admin_update_sos_incident(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_get_sos_incident_summary()','EXECUTE') THEN
    RAISE EXCEPTION 'SOS_GRANT_FAILED: customer/Admin SOS RPC grants are not restricted to authenticated';
  END IF;

  -- Customer booking analytics: exact UI signature, reports guard, date bounds and grants.
  IF to_regprocedure('public.admin_get_customer_booking_analytics(timestamp with time zone,timestamp with time zone)') IS NULL THEN
    RAISE EXCEPTION 'CUSTOMER_ANALYTICS_RPC_FAILED: customer booking analytics RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_get_customer_booking_analytics(timestamp with time zone,timestamp with time zone)'::regprocedure) INTO v_def;
  IF position('reports' in lower(v_def))=0
     OR position('p_to<=p_from' in lower(replace(v_def,' ','')))=0
     OR position('2 years' in lower(v_def))=0
     OR position('ur.role=''customer''' in lower(replace(v_def,' ','')))=0 THEN
    RAISE EXCEPTION 'CUSTOMER_ANALYTICS_GUARD_FAILED: report permission, date validation or customer-role filtering is missing';
  END IF;
  IF NOT has_function_privilege('authenticated','public.admin_get_customer_booking_analytics(timestamp with time zone,timestamp with time zone)','EXECUTE')
     OR has_function_privilege('anon','public.admin_get_customer_booking_analytics(timestamp with time zone,timestamp with time zone)','EXECUTE') THEN
    RAISE EXCEPTION 'CUSTOMER_ANALYTICS_GRANT_FAILED: analytics RPC grants are not restricted to authenticated';
  END IF;

  -- OTP verification report is Reports-scoped and must not be callable by anon.
  IF to_regprocedure('public.admin_get_otp_verification_report()') IS NULL THEN
    RAISE EXCEPTION 'OTP_REPORT_RPC_FAILED: OTP report RPC is missing';
  END IF;
  SELECT pg_get_functiondef('public.admin_get_otp_verification_report()'::regprocedure) INTO v_def;
  IF position('reports' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'OTP_REPORT_PERMISSION_FAILED: OTP report lacks reports permission guard';
  END IF;
  IF NOT has_function_privilege('authenticated','public.admin_get_otp_verification_report()','EXECUTE')
     OR has_function_privilege('anon','public.admin_get_otp_verification_report()','EXECUTE') THEN
    RAISE EXCEPTION 'OTP_REPORT_GRANT_FAILED: OTP report grants are not restricted to authenticated';
  END IF;

  -- Newly aligned Driver subscription and vehicle-fare write paths must remain auditable.
  IF to_regprocedure('public.admin_review_driver_subscription_payment(uuid,text,text)') IS NULL
     OR to_regprocedure('public.admin_set_vehicle_fare_class(uuid,text,text)') IS NULL THEN
    RAISE EXCEPTION 'DRIVER_AUDIT_RPC_FAILED: subscription review or vehicle fare-class RPC is missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_review_driver_subscription_payment(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('is_devboomi_owner' in lower(v_def))=0
     OR position('p_decision is null' in lower(v_def))=0
     OR position('driver_subscription_payment_approved' in lower(v_def))=0
     OR position('driver_subscription_payment_rejected' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'SUBSCRIPTION_REVIEW_AUDIT_FAILED: Owner guard or approve/reject audit coverage is missing';
  END IF;

  SELECT pg_get_functiondef('public.admin_set_vehicle_fare_class(uuid,text,text)'::regprocedure) INTO v_def;
  IF position('driver_verification' in lower(v_def))=0
     OR position('p_fare_category is null' in lower(v_def))=0
     OR position('p_ac_type is null' in lower(v_def))=0
     OR position('vehicle_fare_class_updated' in lower(v_def))=0
     OR position('audit_logs' in lower(v_def))=0
     OR position('old' in lower(v_def))=0
     OR position('new' in lower(v_def))=0 THEN
    RAISE EXCEPTION 'VEHICLE_FARE_AUDIT_FAILED: permission guard or old/new audit snapshot is missing';
  END IF;

  IF NOT has_function_privilege('authenticated','public.admin_review_driver_subscription_payment(uuid,text,text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_set_vehicle_fare_class(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_review_driver_subscription_payment(uuid,text,text)','EXECUTE')
     OR has_function_privilege('anon','public.admin_set_vehicle_fare_class(uuid,text,text)','EXECUTE') THEN
    RAISE EXCEPTION 'DRIVER_AUDIT_GRANT_FAILED: Driver admin RPC grants are not restricted to authenticated';
  END IF;

  RAISE NOTICE 'PASS: Admin role, Owner/Operator, subscription and approval/Char Dham/Parcel OTP/Service Area/Vehicle RPC contracts and grants verified.';
END
$preflight$;

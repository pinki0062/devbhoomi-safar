-- Devbhoomi Safar v70
-- Verify existing Admin write RPCs persist audit_logs entries.
-- The existing RPCs already insert audit rows. A row-level trigger would
-- duplicate those records, so this migration validates coverage only.
DO $audit_check$
DECLARE
  v_missing text[] := ARRAY[]::text[];
  v_name text;
  v_def text;
  v_required text[] := ARRAY[
    'admin_set_driver_status',
    'admin_set_hotel_status',
    'admin_save_fare_rule',
    'admin_save_service_area',
    'admin_save_ad',
    'admin_set_ad_status',
    'admin_save_tour_package',
    'admin_set_tour_package_status'
  ];
BEGIN
  FOREACH v_name IN ARRAY v_required LOOP
    SELECT pg_get_functiondef(p.oid)
      INTO v_def
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = v_name
    ORDER BY p.oid DESC
    LIMIT 1;

    IF v_def IS NULL OR position('audit_logs' IN lower(v_def)) = 0 THEN
      v_missing := array_append(v_missing, v_name);
    END IF;
  END LOOP;

  IF cardinality(v_missing) > 0 THEN
    RAISE EXCEPTION 'Admin audit logging missing in RPCs: %', array_to_string(v_missing, ', ');
  END IF;
END;
$audit_check$;

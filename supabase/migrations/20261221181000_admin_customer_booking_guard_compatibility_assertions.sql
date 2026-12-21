-- Fail-fast compatibility assertions for the Customer account booking guard.
-- This migration intentionally changes no booking rows or service settings.
DO $$
DECLARE
  v_table text;
  v_missing text[] := ARRAY[]::text[];
  v_required_keys text[] := ARRAY[
    'local_taxi','outstation_taxi','sharing_taxi','hotel','parcel','tour_packages'
  ];
  v_key text;
BEGIN
  IF to_regprocedure('private.guard_active_customer_booking()') IS NULL THEN
    RAISE EXCEPTION 'Customer booking guard function is missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='profiles' AND column_name='account_status'
  ) THEN
    RAISE EXCEPTION 'profiles.account_status is required by Customer booking guard';
  END IF;

  FOREACH v_table IN ARRAY ARRAY[
    'bookings','shared_taxi_bookings','hotel_bookings','hotel_booking_groups',
    'parcel_bookings','tour_bookings','char_dham_bookings'
  ] LOOP
    IF to_regclass('public.' || v_table) IS NULL THEN
      v_missing := array_append(v_missing, v_table || ' table');
    ELSIF NOT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema='public' AND table_name=v_table AND column_name='customer_id'
    ) THEN
      v_missing := array_append(v_missing, v_table || '.customer_id');
    END IF;

    IF to_regclass('public.' || v_table) IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM information_schema.triggers
      WHERE trigger_schema='public' AND event_object_table=v_table
        AND trigger_name = CASE v_table
          WHEN 'bookings' THEN 'bookings_require_active_customer'
          WHEN 'shared_taxi_bookings' THEN 'shared_taxi_bookings_require_active_customer'
          WHEN 'hotel_bookings' THEN 'hotel_bookings_require_active_customer'
          WHEN 'hotel_booking_groups' THEN 'hotel_booking_groups_require_active_customer'
          WHEN 'parcel_bookings' THEN 'parcel_bookings_require_active_customer'
          WHEN 'tour_bookings' THEN 'tour_bookings_require_active_customer'
          WHEN 'char_dham_bookings' THEN 'char_dham_bookings_require_active_customer'
        END
        AND event_manipulation='INSERT' AND action_timing='BEFORE'
    ) THEN
      v_missing := array_append(v_missing, v_table || ' customer guard trigger');
    END IF;
  END LOOP;

  IF to_regclass('public.bookings') IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='bookings' AND column_name='booking_type'
  ) THEN
    v_missing := array_append(v_missing, 'bookings.booking_type');
  END IF;

  FOREACH v_key IN ARRAY v_required_keys LOOP
    IF NOT EXISTS (SELECT 1 FROM public.platform_service_settings WHERE service_key=v_key) THEN
      v_missing := array_append(v_missing, 'platform_service_settings.' || v_key);
    END IF;
  END LOOP;

  IF cardinality(v_missing) > 0 THEN
    RAISE EXCEPTION 'Customer booking guard compatibility check failed: %',
      array_to_string(v_missing, ', ');
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.bookings
    WHERE booking_type NOT IN ('local','outstation_personal','outstation_sharing')
  ) THEN
    RAISE EXCEPTION 'Unexpected existing bookings.booking_type value found';
  END IF;
END;
$$;

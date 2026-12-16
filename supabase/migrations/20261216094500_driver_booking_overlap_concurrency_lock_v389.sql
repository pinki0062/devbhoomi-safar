-- v389: Serialize taxi booking acceptance per driver.
-- This closes the race where two concurrent accepts could both pass the
-- schedule-overlap check before either booking is assigned.
DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  IF position('pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0))' in v_def)=0 THEN
    v_def := replace(
      v_def,
      'IF v_driver_id IS NULL THEN RAISE EXCEPTION ''Login required''; END IF;' || chr(10),
      'IF v_driver_id IS NULL THEN RAISE EXCEPTION ''Login required''; END IF;' || chr(10) ||
      '  -- Serialize accept attempts per driver to prevent concurrent schedule-overlap races.' || chr(10) ||
      '  PERFORM pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0));' || chr(10)
    );
    IF position('pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0))' in v_def)=0 THEN
      RAISE EXCEPTION 'Could not insert per-driver advisory lock';
    END IF;
    EXECUTE v_def;
  END IF;
END $$;

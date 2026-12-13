-- Add a server-side guard against taxi bookings scheduled in the past.
-- A 5-minute tolerance allows immediate bookings despite client/network latency.
DO $$
DECLARE
  f record;
  v_definition text;
  v_old text;
BEGIN
  FOR f IN
    SELECT p.oid, pg_get_function_identity_arguments(p.oid) AS args
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='create_taxi_booking_with_quote'
  LOOP
    v_definition := pg_get_functiondef(f.oid);
    IF f.args LIKE '%p_pickup_latitude double precision%' THEN
      v_old := 'if p_distance_km is null or p_distance_km<=0 or p_distance_km>2000 then raise exception ''Valid route distance is required''; end if;';
    ELSE
      v_old := 'IF p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 THEN RAISE EXCEPTION ''Valid route distance is required''; END IF;';
    END IF;
    IF position(v_old in v_definition)=0 THEN
      RAISE EXCEPTION 'Expected distance validation block not found in %', f.oid::regprocedure;
    END IF;
    v_definition := replace(v_definition, v_old,
      v_old || E'\n IF p_scheduled_at < now() - interval ''5 minutes'' THEN RAISE EXCEPTION ''Scheduled time must be current or in the future''; END IF;');
    EXECUTE v_definition;
  END LOOP;
END
$$;

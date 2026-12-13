-- Devbhoomi Safar v85: enforce approved vehicle for Sharing Trip publication
-- and prevent a driver from booking seats on their own trip.
DO $$
DECLARE
  f record;
  v_definition text;
  v_updated text;
BEGIN
  FOR f IN
    SELECT p.oid
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='create_sharing_trip'
  LOOP
    v_definition := pg_get_functiondef(f.oid);
    IF position('v.active=true' in v_definition)=0 THEN
      RAISE EXCEPTION 'Expected active vehicle check missing in %', f.oid::regprocedure;
    END IF;
    v_updated := replace(v_definition, 'v.active=true',
      'v.active=true and v.verification_status=''approved''');
    IF v_updated = v_definition THEN
      RAISE EXCEPTION 'No approved-vehicle guard change made in %', f.oid::regprocedure;
    END IF;
    EXECUTE v_updated;
  END LOOP;

  FOR f IN
    SELECT p.oid
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='book_sharing_seats'
  LOOP
    v_definition := pg_get_functiondef(f.oid);
    IF position('AND driver_id<>auth.uid()' in v_definition)=0 THEN
      v_updated := replace(v_definition,
        'WHERE id=p_trip_id AND status=''scheduled'' AND departure_at>=now()+interval ''2 hours'' AND available_seats>=p_seats',
        'WHERE id=p_trip_id AND driver_id<>auth.uid() AND status=''scheduled'' AND departure_at>=now()+interval ''2 hours'' AND available_seats>=p_seats');
      IF v_updated = v_definition THEN
        RAISE EXCEPTION 'Expected seat reservation guard missing in %', f.oid::regprocedure;
      END IF;
      EXECUTE v_updated;
    END IF;
  END LOOP;
END
$$;

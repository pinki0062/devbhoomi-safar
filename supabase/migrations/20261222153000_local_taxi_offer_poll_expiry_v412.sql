-- v412: Advance expired Local Taxi offers during the Driver's 3-second offer poll.
-- The minute-based pg_cron fallback remains as a recovery path when no Driver is polling.
-- This keeps normal 30-second sequential offers from waiting for the next minute tick.

CREATE INDEX IF NOT EXISTS taxi_local_dispatch_sessions_fare_confirmation_expiry_idx
  ON public.taxi_local_dispatch_sessions(offer_expires_at)
  WHERE status='fare_confirmation';

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO v_def;
  v_old := '  END IF;' || chr(10) || '  RETURN QUERY';
  v_new := '  END IF;' || chr(10) ||
    '  PERFORM public.driver_advance_expired_local_taxi_dispatches();' || chr(10) ||
    '  RETURN QUERY';
  IF position(v_old in v_def)=0 THEN
    RAISE EXCEPTION 'Could not insert expiry advancement into Driver offer polling RPC';
  END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

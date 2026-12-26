-- Run only inside a transaction destined for ROLLBACK. First execute the
-- staging-rollback.sql prefix up to (but not including) DO $$DECLARE pair jsonb;.
-- Synthetic race injection into the real lock helper emulates a return-window
-- publication becoming visible during the lock wait. Never deploy this helper.
RESET ROLE;
CREATE OR REPLACE FUNCTION private.round_trip_lock(p_driver uuid,p_vehicle uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF p_driver IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended(p_driver::text,913)); END IF;
 IF p_vehicle IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended(p_vehicle::text,914)); END IF;
 IF p_driver='00000000-0000-4000-8000-000000000303' AND p_vehicle='00000000-0000-4000-8100-000000000303'
    AND current_setting('dsafar.qa.inject_return_conflict',true)='1' THEN
  PERFORM set_config('dsafar.qa.inject_return_conflict','0',true);
  INSERT INTO public.driver_personal_outstation_routes(driver_id,vehicle_id,pickup,drop_location,pickup_place_id,drop_place_id,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,departure_at,distance_km,route_duration_minutes)
  VALUES(p_driver,p_vehicle,'QA Round B','QA Round A','fixture-b','fixture-a',29.005,78.025,29.005,78.005,date_trunc('day',now())+interval '2 days 7 hours',31,60);
 END IF;
END$$;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims','{"role":"service_role"}',true),set_config('request.jwt.claim.sub','',true);
DO $$DECLARE q jsonb; s timestamptz:=date_trunc('day',now())+interval '2 days 3 hours'; r timestamptz:=s+interval '4 hours';
BEGIN
 q:=public.quote_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',s,r,30,31,60,70,29.005,78.005,29.005,78.025);
 BEGIN
  PERFORM set_config('dsafar.qa.inject_return_conflict','1',true);
  PERFORM public.book_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',s,r,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified','[]',(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);
  RAISE EXCEPTION 'FAIL: conflicting return publication accepted after initial quote';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM<>'Vehicle or driver unavailable for the full round trip' THEN RAISE; END IF;
 END;
END$$;
RESET ROLE;
DO $$BEGIN
 IF EXISTS(SELECT 1 FROM public.bookings WHERE customer_id='00000000-0000-4000-8000-000000000304') THEN RAISE EXCEPTION 'booking persisted despite race rejection'; END IF;
END$$;
SELECT 'PASS: injected return-window publication detected after locking; no booking created (simulated interleaving, not real simultaneous clients)' AS lock_recheck_qa;

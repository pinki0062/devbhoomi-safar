-- Append to existing round-trip rollback fixture inside the same transaction.
DO $$BEGIN
 IF EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('create_sharing_trip','create_sharing_trip_from_approved_seat_layout') AND has_function_privilege('authenticated',p.oid,'EXECUTE'))
 OR has_function_privilege('authenticated','public.publish_verified_sharing_one_way(uuid,uuid,text,text,timestamptz,integer,numeric,integer,double precision,double precision,double precision,double precision,text,text,uuid)','EXECUTE') THEN RAISE EXCEPTION 'Client can publish untrusted route metrics';END IF;
END$$;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims','{"role":"service_role"}',true);
DO $$DECLARE start_at timestamptz:=date_trunc('day',now())+interval '6 days 4 hours';a uuid;b uuid;
 d uuid:='00000000-0000-4000-8000-000000000302';v uuid:='00000000-0000-4000-8100-000000000302';area uuid:='00000000-0000-4000-8800-000000000301';
BEGIN
 BEGIN PERFORM public.publish_verified_sharing_one_way(d,v,'QA Round A','QA Round B',start_at,4,30,60,0,0,29.005,78.025,'fixture-a','fixture-b',area);RAISE EXCEPTION 'Unverified pickup accepted';EXCEPTION WHEN raise_exception THEN IF SQLERRM='Unverified pickup accepted' THEN RAISE;END IF;END;
 a:=public.publish_verified_sharing_one_way(d,v,'QA Round A','QA Round B',start_at,4,30,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b',area);
 BEGIN PERFORM public.publish_verified_sharing_one_way(d,v,'QA Round A','QA Round B',start_at+interval '30 minutes',4,30,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b',area);RAISE EXCEPTION 'Overlapping one-way allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='Overlapping one-way allowed' THEN RAISE;END IF;END;
 b:=public.publish_verified_sharing_one_way(d,v,'QA Round A','QA Round B',start_at+interval '2 hours',4,30,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b',area);
 IF a IS NULL OR b IS NULL OR a=b THEN RAISE EXCEPTION 'Nonoverlapping departure blocked';END IF;
 PERFORM set_config('dsafar.fixture.oneway_a',a::text,true);PERFORM set_config('dsafar.fixture.oneway_b',b::text,true);
END$$;
RESET ROLE;
DO $$BEGIN IF (SELECT count(*) FROM private.sharing_verified_one_way_intervals WHERE trip_id IN(current_setting('dsafar.fixture.oneway_a')::uuid,current_setting('dsafar.fixture.oneway_b')::uuid) AND duration_minutes=60)<>2 THEN RAISE EXCEPTION 'Verified duration not persisted';END IF;END$$;
SELECT 'PASS: trusted one-way publication, authoritative pickup, no client distance RPC, overlapping one-way denied, separated departures and durations preserved; prior round-trip assertions passed' AS one_way_qa;

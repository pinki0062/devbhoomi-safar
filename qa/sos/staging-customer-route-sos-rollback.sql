-- Run after existing staging_booking_replacement_fixture.sql within one rollback transaction.
-- Its fixture users have no real push devices. Never create real emergency calls.
SET LOCAL ROLE authenticated;
DO $$DECLARE a uuid;b uuid;g uuid;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 BEGIN PERFORM public.create_customer_sos_incident('00000000-0000-4000-8200-000000000301');RAISE EXCEPTION 'unrelated booking SOS accepted';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 g:=public.create_customer_sos_incident(NULL,NULL,NULL,NULL,'Generic rollback fixture');
 PERFORM set_config('dsafar.qa.general_sos',g::text,true);
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000304',true);
 a:=public.create_customer_sos_incident(NULL,NULL,NULL,NULL,'Route rollback fixture');
 b:=public.create_customer_sos_incident(NULL,NULL,NULL,NULL,'Route retry');
 IF a IS NULL OR a IS DISTINCT FROM b THEN RAISE EXCEPTION 'customer route dedupe failed';END IF;
 PERFORM set_config('dsafar.qa.route_sos',a::text,true);
END$$;
RESET ROLE;
DO $$DECLARE i uuid:=current_setting('dsafar.qa.route_sos')::uuid;g uuid:=current_setting('dsafar.qa.general_sos')::uuid;BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.sos_incidents WHERE id=i AND booking_id='00000000-0000-4000-8200-000000000301' AND driver_id='00000000-0000-4000-8000-000000000303' AND owner_id='00000000-0000-4000-8000-000000000302') THEN RAISE EXCEPTION 'active replacement-driver route not derived';END IF;
 IF (SELECT count(*) FROM public.notifications WHERE entity_id=i AND entity_type='sos_incident' AND user_id IN ('00000000-0000-4000-8000-000000000301','00000000-0000-4000-8000-000000000302','00000000-0000-4000-8000-000000000303'))<>3
 OR EXISTS(SELECT 1 FROM public.notifications n WHERE n.entity_id=i AND n.user_id NOT IN ('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8000-000000000303') AND NOT EXISTS(SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=n.user_id AND aa.active AND (aa.admin_level='owner' OR (aa.admin_level='operator' AND jsonb_typeof(aa.permission_set)='array' AND aa.permission_set?'complaints')))) THEN RAISE EXCEPTION 'wrong SOS recipients';END IF;
 IF EXISTS(SELECT 1 FROM public.sos_incidents WHERE id=g AND (booking_id IS NOT NULL OR driver_id IS NOT NULL OR owner_id IS NOT NULL)) OR EXISTS(SELECT 1 FROM public.notifications n WHERE n.entity_id=g AND NOT EXISTS(SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=n.user_id AND aa.active AND (aa.admin_level='owner' OR (aa.admin_level='operator' AND jsonb_typeof(aa.permission_set)='array' AND aa.permission_set?'complaints')))) OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE entity_id=g AND user_id='00000000-0000-4000-8000-000000000301') THEN RAISE EXCEPTION 'general SOS guessed a recipient';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.audit_logs WHERE target_id=i AND action='customer_sos_triggered') THEN RAISE EXCEPTION 'SOS audit missing';END IF;
END$$;
SELECT 'PASS: customer SOS assigned replacement driver, vehicle owner and authorized admin, generic admin-only, ownership, idempotency and audit; no real push/call' AS sos_qa;
-- Second customer now has a confirmed seat on the started synthetic Sharing trip.
INSERT INTO public.shared_taxi_bookings(id,trip_id,customer_id,seats_booked,amount,status)
VALUES('00000000-0000-4000-8990-000000000305','00000000-0000-4000-8500-000000000302','00000000-0000-4000-8000-000000000305',1,200,'confirmed');
SET LOCAL ROLE authenticated;
DO $$DECLARE s uuid;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 s:=public.create_customer_sos_incident(NULL,NULL,NULL,NULL,'Sharing rollback fixture');
 IF s=current_setting('dsafar.qa.general_sos')::uuid THEN RAISE EXCEPTION 'distinct emergency context suppressed';END IF;
 PERFORM set_config('dsafar.qa.sharing_sos',s::text,true);
END$$;
RESET ROLE;
DO $$DECLARE i uuid:=current_setting('dsafar.qa.sharing_sos')::uuid;BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.sos_incidents WHERE id=i AND trip_id='00000000-0000-4000-8500-000000000302' AND driver_id='00000000-0000-4000-8000-000000000302' AND owner_id='00000000-0000-4000-8000-000000000302') THEN RAISE EXCEPTION 'confirmed sharing ride not derived';END IF;
 IF (SELECT count(*) FROM public.notifications WHERE entity_id=i AND user_id='00000000-0000-4000-8000-000000000302')<>1 THEN RAISE EXCEPTION 'sharing driver-owner notification missing or duplicated';END IF;
END$$;
SELECT 'PASS: both Personal actual replacement and confirmed Sharing route SOS; general context; ownership; dedupe; audit, no external send' AS sos_full_qa;

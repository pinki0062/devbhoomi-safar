-- Append to synthetic round-trip + verified-one-way + two-stops rollback fixtures.
DO $$DECLARE f record; out uuid:=current_setting('dsafar.fixture.outbound')::uuid;p uuid:=current_setting('dsafar.fixture.personal_booking')::uuid;BEGIN
 IF (SELECT count(*) FROM public.fare_rules WHERE active AND (vehicle_category LIKE 'sharing_%' OR vehicle_category LIKE 'personal_%'))<>20 THEN RAISE EXCEPTION 'Approved separate chart missing';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.fare_rules WHERE active AND vehicle_category='sharing_tempo_traveller' AND area_type='hilly' AND per_km=32) OR
 NOT EXISTS(SELECT 1 FROM public.fare_rules WHERE active AND vehicle_category='personal_tempo_traveller' AND area_type='plain' AND per_km=65 AND personal_booking_charge=0) THEN RAISE EXCEPTION 'Tempo rates are not approved chart';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.shared_taxi_trips WHERE id=out AND total_route_fare=800) THEN RAISE EXCEPTION 'Sharing approved minimum not independently applied';END IF;
 SELECT fare_quote,fare_snapshot INTO f FROM public.bookings WHERE id=p;
 IF (f.fare_snapshot->>'rate_per_km')::numeric<>34 OR (f.fare_snapshot->'round_trip'->>'return_rate_per_km')::numeric<>34 OR f.fare_quote<>2274 THEN RAISE EXCEPTION 'Personal fare mixed with Sharing: %',f.fare_quote;END IF;
END$$;
-- Owner can edit a mode fare; unrelated actor cannot. Earlier booking remains frozen.
SET LOCAL ROLE authenticated;
DO $$DECLARE r uuid;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000304',true);
 BEGIN PERFORM public.admin_save_mode_fare_rule_v4(NULL,'plain','sharing_sedan',50,800,21,2,0,20,0,0,now(),true,0,0);RAISE EXCEPTION 'Customer changed fare';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000301',true);
 SELECT public.admin_save_mode_fare_rule_v4(NULL,'plain','sharing_sedan',50,800,21,2,0,20,0,0,now(),true,0,0) INTO r;
 IF r IS NULL THEN RAISE EXCEPTION 'Owner mode fare update failed';END IF;
END$$;
RESET ROLE;
DO $$BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.fare_rules WHERE vehicle_category='sharing_sedan' AND area_type='plain' AND active AND per_km=21) OR NOT EXISTS(SELECT 1 FROM public.shared_taxi_trips WHERE id=current_setting('dsafar.fixture.outbound')::uuid AND total_route_fare=800) THEN RAISE EXCEPTION 'Fare change affected old confirmed booking';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.fare_rules WHERE active AND vehicle_category='personal_sedan' AND area_type='plain' AND per_km=34) THEN RAISE EXCEPTION 'Sharing admin change affected Personal';END IF;
END$$;
SELECT 'PASS: separate approved Sharing/Personal category rates including Tempo, transparent minimum, Personal booking charge, authorized edits and frozen old quote' AS mode_fare_qa;
-- Registration and normal driver work stay available when subscription switch is OFF.
UPDATE public.driver_subscriptions SET exempt_by_admin=false,status='inactive' WHERE driver_id='00000000-0000-4000-8000-000000000303';
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims',jsonb_build_object('role','service_role')::text,true);
SELECT public.publish_verified_personal_route('00000000-0000-4000-8000-000000000303','00000000-0000-4000-8100-000000000303','QA Round A','QA Round B','fixture-a','fixture-b',29.005,78.005,29.005,78.025,date_trunc('day',now())+interval '11 days 3 hours',30,60,'00000000-0000-4000-8800-000000000301');
RESET ROLE;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims','{"role":"service_role"}',true);
DO $$DECLARE q jsonb;out_at timestamptz:=date_trunc('day',now())+interval '11 days 3 hours';BEGIN
 q:=public.quote_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',out_at,out_at+interval '4 hours',30,31,60,70,29.005,78.005,29.005,78.025);
 IF q->>'vehicle_id'<>'00000000-0000-4000-8100-000000000303' OR (q->>'rate_per_km')::numeric<>34 THEN RAISE EXCEPTION 'OFF subscription blocked approved driver or incorrect rate';END IF;
END$$;
RESET ROLE;
SELECT 'PASS: approved mode fares, quote snapshots, Owner edit, and Personal publication/quote without paid subscription when switch OFF' AS mode_fare_final_qa;

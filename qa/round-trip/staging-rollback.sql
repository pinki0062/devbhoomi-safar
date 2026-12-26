-- Synthetic Staging-only rollback setup reused from previously tested fixture; never send a provider call, SOS call or persist fixture users.
DO $$BEGIN IF EXISTS(SELECT 1 FROM public.device_push_tokens) THEN RAISE EXCEPTION 'Require zero push devices for isolated fixture'; END IF; END$$;
INSERT INTO auth.users(id,aud,role,phone,phone_confirmed_at)
SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,'authenticated','authenticated','916000000'||i,now()
FROM generate_series(301,306) i;
INSERT INTO public.profiles(id,phone,full_name,account_status)
SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,'6000000'||i,'Rollback fixture '||i,'active'
FROM generate_series(301,306) i ON CONFLICT(id) DO UPDATE SET account_status='active';
INSERT INTO public.admin_accounts(user_id,admin_level) VALUES('00000000-0000-4000-8000-000000000301','owner');
INSERT INTO public.user_roles(user_id,role) VALUES
 ('00000000-0000-4000-8000-000000000302','driver'),('00000000-0000-4000-8000-000000000303','driver'),
 ('00000000-0000-4000-8000-000000000304','customer'),('00000000-0000-4000-8000-000000000305','customer'),('00000000-0000-4000-8000-000000000306','hotel_owner');
INSERT INTO public.partner_self_declarations(user_id,partner_type,document_version,language,document_snapshot)
SELECT ('00000000-0000-4000-8000-'||lpad(v.i::text,12,'0'))::uuid,d.partner_type,d.version,'hi',to_jsonb(d)
FROM (VALUES(302,'driver'),(303,'driver'),(306,'hotel_owner')) v(i,kind)
JOIN public.partner_declaration_documents d ON d.active AND d.partner_type=v.kind;
INSERT INTO public.driver_profiles(user_id) VALUES('00000000-0000-4000-8000-000000000302'),('00000000-0000-4000-8000-000000000303');
INSERT INTO public.vehicles(id,driver_id,owner_id,category,registration_number,seats,rto_fare_category)
VALUES('00000000-0000-4000-8100-000000000302','00000000-0000-4000-8000-000000000302','00000000-0000-4000-8000-000000000302','sedan','QAFIXTURE302',4,'sadharan'),
('00000000-0000-4000-8100-000000000303','00000000-0000-4000-8000-000000000303','00000000-0000-4000-8000-000000000303','sedan','QAFIXTURE303',4,'sadharan');
DO $$DECLARE i integer; uid uuid; vid uuid; typ text; docpath text; exp date;
BEGIN
 FOR i IN 302..303 LOOP
  uid:=('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid;
  vid:=('00000000-0000-4000-8100-'||lpad(i::text,12,'0'))::uuid;
  PERFORM set_config('request.jwt.claim.sub',uid::text,true);
  FOREACH typ IN ARRAY ARRAY['identity','license','live_photo','rc','pollution','insurance','fitness','permit'] LOOP
    docpath:=uid::text||'/fixture-'||typ||'.jpg';
    exp:=CASE WHEN typ IN ('license','pollution','insurance','fitness','permit') THEN current_date+365 ELSE NULL END;
    INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('driver-documents',docpath,uid::text,'{"mimetype":"image/jpeg","size":1024}'::jsonb);
    INSERT INTO public.driver_documents(driver_id,vehicle_id,document_type,storage_path,review_status,expires_at)
    VALUES(uid,CASE WHEN typ IN ('rc','pollution','insurance','fitness','permit') THEN vid ELSE NULL END,typ,docpath,'approved',exp);
  END LOOP;
  UPDATE public.vehicles SET rc_passenger_capacity=4,rc_capacity_verified=true,rc_capacity_verified_by='00000000-0000-4000-8000-000000000301',rc_capacity_verified_at=now(),active=true,verification_status='approved' WHERE id=vid;
  UPDATE public.driver_profiles SET verification_status='approved',online=true WHERE user_id=uid;
 END LOOP;
END $$;
-- Test synthetic polygons and accounts only inside transaction; no external push, maps, calls or OTP.
-- Run with the candidate migration enclosed in BEGIN ... ROLLBACK.
DO $$BEGIN IF EXISTS(SELECT 1 FROM public.service_areas WHERE boundary_geojson IS NOT NULL) THEN RAISE EXCEPTION 'Fixture requires no configured boundaries'; END IF;END$$;
INSERT INTO public.service_areas(id,district,locality,area_type,active,boundary_geojson) VALUES
('00000000-0000-4000-8800-000000000301','हरिद्वार','QA Round A','plain',true,'{"type":"Polygon","coordinates":[[[78,29],[78.01,29],[78.01,29.01],[78,29.01],[78,29]]]}'::jsonb),
('00000000-0000-4000-8800-000000000302','हरिद्वार','QA Round B','plain',true,'{"type":"Polygon","coordinates":[[[78.02,29],[78.03,29],[78.03,29.01],[78.02,29.01],[78.02,29]]]}'::jsonb);
UPDATE public.driver_profiles SET selected_districts=ARRAY['हरिद्वार'] WHERE user_id IN ('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8000-000000000303');
UPDATE public.vehicles SET ac_type='non_ac' WHERE id IN ('00000000-0000-4000-8100-000000000302','00000000-0000-4000-8100-000000000303');
INSERT INTO public.driver_subscriptions(driver_id,exempt_by_admin) VALUES('00000000-0000-4000-8000-000000000302',true),('00000000-0000-4000-8000-000000000303',true) ON CONFLICT(driver_id) DO UPDATE SET exempt_by_admin=true;
INSERT INTO public.vehicle_seat_layouts(vehicle_id,seat_code,seat_zone,row_number,position_label,is_admin_approved)
SELECT '00000000-0000-4000-8100-000000000302','F'||n,CASE WHEN n=1 THEN 'front' ELSE 'rear' END,CASE WHEN n=1 THEN 1 ELSE 2 END,'Fixture seat '||n,true FROM generate_series(1,4) n;
DO $$BEGIN
 IF has_function_privilege('authenticated','public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer)','EXECUTE') OR has_function_privilege('authenticated','public.publish_verified_personal_route(uuid,uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer,uuid)','EXECUTE') THEN RAISE EXCEPTION 'Client may forge Personal publication route metrics'; END IF;
 IF has_function_privilege('authenticated','public.publish_sharing_round_trip(uuid,uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'Client may forge verified route'; END IF;
 IF has_function_privilege('anon','public.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric)','EXECUTE') THEN RAISE EXCEPTION 'Anonymous two-leg seat booking allowed'; END IF;
 IF has_function_privilege('authenticated','public.book_personal_round_trip_server(uuid,text,text,text,timestamptz,timestamptz,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,text,jsonb,uuid,numeric)','EXECUTE') THEN RAISE EXCEPTION 'Client may forge personal route'; END IF;
END$$;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims',jsonb_build_object('role','service_role')::text,true);
-- Personal driver advertises a one-way departure; a customer's round reservation will bind both legs to this vehicle.
SELECT public.publish_verified_personal_route('00000000-0000-4000-8000-000000000303','00000000-0000-4000-8100-000000000303','QA Round A','QA Round B','fixture-a','fixture-b',29.005,78.005,29.005,78.025,date_trunc('day',now())+interval '2 days 3 hours',30,60,'00000000-0000-4000-8800-000000000301');
RESET ROLE;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims','{"role":"service_role"}',true),set_config('request.jwt.claim.sub','',true);
DO $$DECLARE pair jsonb; q jsonb; b jsonb; start_at timestamptz:=date_trunc('day',now())+interval '2 days 3 hours'; return_at timestamptz:=start_at+interval '4 hours';
BEGIN
 IF public.resolve_round_trip_service_area(29.005,78.005)->>'id'<>'00000000-0000-4000-8800-000000000301' THEN RAISE EXCEPTION 'Wrong verified area'; END IF;
 BEGIN PERFORM public.resolve_round_trip_service_area(0,0); RAISE EXCEPTION 'Unconfigured area passed'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Unconfigured area passed' THEN RAISE; END IF; END;
 BEGIN PERFORM public.publish_sharing_round_trip('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','QA Round A','QA Round B',start_at,start_at+interval '30 minutes',4,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','00000000-0000-4000-8800-000000000301','00000000-0000-4000-8800-000000000302'); RAISE EXCEPTION 'Impossible return time accepted'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Impossible return time accepted' THEN RAISE; END IF; END;
 pair:=public.publish_sharing_round_trip('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','QA Round A','QA Round B',start_at,return_at,4,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','00000000-0000-4000-8800-000000000301','00000000-0000-4000-8800-000000000302');
 IF pair->>'outbound_trip_id' IS NULL OR pair->>'return_trip_id' IS NULL OR pair->>'outbound_trip_id'=pair->>'return_trip_id' THEN RAISE EXCEPTION 'No distinct pair'; END IF;
 PERFORM set_config('dsafar.fixture.outbound',pair->>'outbound_trip_id',true);PERFORM set_config('dsafar.fixture.return',pair->>'return_trip_id',true);
 BEGIN PERFORM public.publish_sharing_round_trip('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','QA Round A','QA Round B',start_at+interval '1 hour',return_at+interval '1 hour',4,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','00000000-0000-4000-8800-000000000301','00000000-0000-4000-8800-000000000302'); RAISE EXCEPTION 'Overlap accepted'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Overlap accepted' THEN RAISE; END IF; END;
 q:=public.quote_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',start_at,return_at,30,31,60,70,29.005,78.005,29.005,78.025);
 IF (q->>'total_fare')::numeric<>(q->'round_trip'->>'outbound_fare')::numeric+(q->'round_trip'->>'return_fare')::numeric THEN RAISE EXCEPTION 'Both-way fare not summed'; END IF;
 -- Exercise the original direct booking in a subtransaction, then retain the two-stop fixture for inspection.
 DECLARE
   approved jsonb := '[{"address":"QA Round A, हरिद्वार","latitude":29.006,"longitude":78.006,"place_id":"fixture-1"},
                       {"address":"QA Round B, हरिद्वार","latitude":29.006,"longitude":78.024,"place_id":"fixture-2"}]';
   candidate jsonb;
 BEGIN
   FOR candidate IN SELECT * FROM unnest(ARRAY[
     approved || jsonb_build_array(approved->0),
     jsonb_set(approved,'{1,longitude}','78.015'),
     '[]'::jsonb
   ]) LOOP
     BEGIN
       b:=public.book_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',start_at,return_at,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified',candidate,(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);
       IF candidate<>'[]'::jsonb THEN RAISE EXCEPTION 'Invalid stops accepted'; END IF;
       IF b->>'bookingId' IS NULL THEN RAISE EXCEPTION 'Direct booking missing'; END IF;
       RAISE EXCEPTION USING ERRCODE='Z3801', MESSAGE='Rollback direct fixture';
     EXCEPTION
       WHEN SQLSTATE 'Z3801' THEN NULL;
       WHEN raise_exception THEN
         IF SQLERRM IS DISTINCT FROM (CASE
           WHEN jsonb_array_length(candidate)=3 THEN 'Maximum two outbound stops'
           WHEN candidate<>'[]'::jsonb THEN 'A unique configured Pickup Service Area boundary is required'
         END) THEN RAISE; END IF;
     END;
   END LOOP;
 b:=public.book_personal_round_trip_server('00000000-0000-4000-8000-000000000304','sedan','QA Round A','QA Round B',start_at,return_at,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified',approved,(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);
 END;
 IF b->>'bookingId' IS NULL THEN RAISE EXCEPTION 'Personal round booking missing'; END IF;
 PERFORM set_config('dsafar.fixture.personal_booking',b->>'bookingId',true);
 BEGIN PERFORM public.book_personal_round_trip_server('00000000-0000-4000-8000-000000000305','sedan','QA Round A','QA Round B',start_at,return_at,30,31,60,70,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified','[]',(q->>'availability_id')::uuid,(q->>'total_fare')::numeric); RAISE EXCEPTION 'Duplicate vehicle reservation succeeded'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Duplicate vehicle reservation succeeded' THEN RAISE; END IF; END;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"role":"authenticated"}',true),set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000304',true);
DO $$DECLARE o uuid:=current_setting('dsafar.fixture.outbound')::uuid; r uuid:=current_setting('dsafar.fixture.return')::uuid; passenger jsonb:='[{"seat_code":"F1","full_name":"Fixture Rider","age":25,"gender":"prefer_not_to_say","phone":"6000000304","insurance_consent":true}]'; result jsonb;
BEGIN
 result:=public.book_sharing_round_trip(o,r,ARRAY['F1'],ARRAY['F2'],passenger,'self',NULL,NULL);
 IF result->>'outbound_booking_id' IS NULL OR result->>'return_booking_id' IS NULL THEN RAISE EXCEPTION 'Seat pair missing'; END IF;
 PERFORM set_config('dsafar.fixture.outbound_booking',result->>'outbound_booking_id',true);PERFORM set_config('dsafar.fixture.return_booking',result->>'return_booking_id',true);
END$$;
RESET ROLE;
DO $$BEGIN
 IF (SELECT count(*) FROM public.shared_taxi_bookings WHERE id IN (current_setting('dsafar.fixture.outbound_booking')::uuid,current_setting('dsafar.fixture.return_booking')::uuid))<>2 THEN RAISE EXCEPTION 'Both seat bookings missing'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.bookings WHERE id=current_setting('dsafar.fixture.personal_booking')::uuid AND fare_snapshot->'round_trip' IS NOT NULL AND fare_quote=(fare_snapshot->>'total_fare')::numeric) THEN RAISE EXCEPTION 'Round trip fare snapshot missing'; END IF;
END$$;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
DO $$DECLARE o uuid:=current_setting('dsafar.fixture.outbound')::uuid;r uuid:=current_setting('dsafar.fixture.return')::uuid;
 second jsonb:='[{"seat_code":"F1","full_name":"Second Fixture Rider","age":30,"gender":"prefer_not_to_say","phone":"6000000305","insurance_consent":true}]';
 failed_pair jsonb:='[{"seat_code":"F3","full_name":"Second Fixture Rider","age":30,"gender":"prefer_not_to_say","phone":"6000000305","insurance_consent":true}]';
BEGIN
 -- F1 is requested on outbound by customer A; same physical seat is independently available on return.
 IF public.book_sharing_seat_numbers_with_passengers(r,ARRAY['F1'],second,'self',NULL,NULL) IS NULL THEN RAISE EXCEPTION 'Independent return seat was not bookable'; END IF;
 BEGIN PERFORM public.book_sharing_round_trip(o,r,ARRAY['F3'],ARRAY['F2'],failed_pair,'self',NULL,NULL); RAISE EXCEPTION 'Already requested return seat was accepted'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Already requested return seat was accepted' THEN RAISE; END IF; END;
END$$;
RESET ROLE;
DO $$BEGIN
 IF (SELECT count(*) FROM public.shared_taxi_bookings WHERE trip_id=current_setting('dsafar.fixture.outbound')::uuid)<>1 THEN RAISE EXCEPTION 'Failed return seat did not roll back outbound request'; END IF;
 IF (SELECT count(*) FROM public.shared_taxi_bookings WHERE trip_id=current_setting('dsafar.fixture.return')::uuid)<>2 THEN RAISE EXCEPTION 'Independent return seats not preserved'; END IF;
END$$;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims',jsonb_build_object('role','service_role')::text,true);
DO $$DECLARE start_at timestamptz:=date_trunc('day',now())+interval '2 days 4 hours';BEGIN
 BEGIN PERFORM public.publish_verified_personal_route('00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','QA Round A','QA Round B','fixture-a','fixture-b',29.005,78.005,29.005,78.025,start_at,30,60,'00000000-0000-4000-8800-000000000301'); RAISE EXCEPTION 'Personal route overlapped Sharing pair'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='Personal route overlapped Sharing pair' THEN RAISE; END IF; END;
END$$;
RESET ROLE;
DO $$BEGIN
 IF NOT EXISTS (SELECT FROM public.bookings WHERE id=current_setting('dsafar.fixture.personal_booking')::uuid
   AND jsonb_array_length(route_stops)=2 AND route_stops->0->>'address'='QA Round A, हरिद्वार'
   AND route_stops->1->>'address'='QA Round B, हरिद्वार')
 THEN RAISE EXCEPTION 'Ordered approved stops not preserved'; END IF;
END$$;
SELECT 'PASS: service-only ACL, polygon verification, wrong return rejection, two-leg Sharing pair and separate seats, failed return rollback, cross-mode overlap, approved two-stop order and invalid stop denial, Personal both-way fare and exclusive vehicle reservation' AS result;

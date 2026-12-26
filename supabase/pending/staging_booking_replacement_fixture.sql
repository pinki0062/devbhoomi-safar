-- Synthetic Staging-only rollback fixture; never send a provider call, SOS call or persist fixture users.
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
-- Approved fixture vehicle, no actual document or vehicle is represented by these rows.
SET LOCAL ROLE authenticated;
DO $$DECLARE request uuid; v_authorization_id uuid; starts timestamptz:=now()+interval '1 hour'; ends timestamptz:=now()+interval '2 days'; booking uuid:='00000000-0000-4000-8200-000000000301';
BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000302',true);
 IF NOT EXISTS(SELECT 1 FROM public.driver_search_approved_replacement_candidates('6000000303')) THEN RAISE EXCEPTION 'candidate missing'; END IF;
 request:=public.driver_request_vehicle_replacement('00000000-0000-4000-8100-000000000302','00000000-0000-4000-8000-000000000303','Fixture leave',starts,ends);
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 BEGIN PERFORM public.admin_review_vehicle_driver_change(request,'approved',true,'Fixture'); RAISE EXCEPTION 'non-admin approved'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.vehicle_owner_approve_driver_change(request); RAISE EXCEPTION 'unrelated owner approved'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='unrelated owner approved' THEN RAISE; END IF; END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000301',true);
 IF NOT EXISTS(SELECT 1 FROM public.admin_list_vehicle_driver_change_requests() q WHERE q.request_id=request) THEN RAISE EXCEPTION 'admin queue missing'; END IF;
 v_authorization_id:=public.admin_review_vehicle_driver_change(request,'approved',true,'Fixture');
 IF v_authorization_id IS NULL THEN RAISE EXCEPTION 'authorization not issued'; END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000303',true);
 IF NOT EXISTS(SELECT 1 FROM public.driver_list_my_vehicle_driver_changes() q WHERE q.request_id=request AND q.status='approved') THEN RAISE EXCEPTION 'replacement authorization not listed'; END IF;
END $$;
RESET ROLE;
-- Insert quote fixture through actual booking table triggers, never the paid routing service.
INSERT INTO public.bookings(id,customer_id,booking_type,pickup,drop_location,scheduled_at,vehicle_category,fare_quote,fare_snapshot)
VALUES('00000000-0000-4000-8200-000000000301','00000000-0000-4000-8000-000000000304','outstation_personal','ऋषिकुल','ऋषिकेश',now()+interval '3 hours','sedan',700,
 jsonb_build_object('driver_id','00000000-0000-4000-8000-000000000302','vehicle_id','00000000-0000-4000-8100-000000000302','distance_km',30));
SET LOCAL ROLE authenticated;
DO $$BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000302',true);
 IF EXISTS(SELECT 1 FROM public.driver_list_open_taxi_bookings() b WHERE b.id='00000000-0000-4000-8200-000000000301') THEN RAISE EXCEPTION 'absent driver sees ride'; END IF;
 BEGIN PERFORM public.driver_accept_taxi_booking('00000000-0000-4000-8200-000000000301'); RAISE EXCEPTION 'absent driver accepted'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='absent driver accepted' THEN RAISE;END IF; END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000303',true);
 IF NOT EXISTS(SELECT 1 FROM public.driver_list_open_taxi_bookings() b WHERE b.id='00000000-0000-4000-8200-000000000301') THEN RAISE EXCEPTION 'replacement booking not listed'; END IF;
 IF NOT public.driver_accept_taxi_booking('00000000-0000-4000-8200-000000000301') THEN RAISE EXCEPTION 'replacement acceptance failed'; END IF;
END $$;
RESET ROLE;
DO $$BEGIN IF NOT EXISTS(SELECT 1 FROM public.bookings WHERE id='00000000-0000-4000-8200-000000000301' AND status='accepted' AND driver_id='00000000-0000-4000-8000-000000000303' AND actual_driver_id=driver_id AND registered_driver_id='00000000-0000-4000-8000-000000000302' AND actual_driver_snapshot->>'is_replacement'='true' AND NOT actual_driver_snapshot?'phone') THEN RAISE EXCEPTION 'actual driver not saved'; END IF; END$$;
-- Ride start OTP: actual existing verified booking with actual replacement driver.
SET LOCAL ROLE service_role;
DO $$BEGIN
 IF public.service_generate_taxi_ride_otp('00000000-0000-4000-8200-000000000301','00000000-0000-4000-8000-000000000305',repeat('a',64))<>'forbidden' THEN RAISE EXCEPTION 'wrong taxi customer';END IF;
 IF public.service_generate_taxi_ride_otp('00000000-0000-4000-8200-000000000301','00000000-0000-4000-8000-000000000304',repeat('a',64))<>'generated' THEN RAISE EXCEPTION 'taxi OTP was not generated';END IF;
 IF public.service_generate_taxi_ride_otp('00000000-0000-4000-8200-000000000301','00000000-0000-4000-8000-000000000304',repeat('b',64))<>'cooldown' THEN RAISE EXCEPTION 'taxi cooldown failed';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
DO $$DECLARE r jsonb;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000302',true);
 r:=public.driver_verify_taxi_ride_start_otp_atomic('00000000-0000-4000-8200-000000000301',repeat('a',64));IF r->>'code'<>'forbidden' THEN RAISE EXCEPTION 'wrong taxi operator accepted'; END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000303',true);
 r:=public.driver_verify_taxi_ride_start_otp_atomic('00000000-0000-4000-8200-000000000301',repeat('b',64));IF r->>'code'<>'incorrect_otp' THEN RAISE EXCEPTION 'wrong ride OTP accepted'; END IF;
 r:=public.driver_verify_taxi_ride_start_otp_atomic('00000000-0000-4000-8200-000000000301',repeat('a',64));IF r->>'ok'<>'true' THEN RAISE EXCEPTION 'ride start not confirmed: %',r; END IF;
 r:=public.driver_verify_taxi_ride_start_otp_atomic('00000000-0000-4000-8200-000000000301',repeat('a',64));IF r->>'code'<>'otp_already_used' THEN RAISE EXCEPTION 'taxi replay accepted'; END IF;
END$$;
RESET ROLE;
-- Hotel booking uses the deployed customer RPC, inventory and owner confirmation.
INSERT INTO public.hotels(id,owner_id,name,address,approval_status)
VALUES('00000000-0000-4000-8300-000000000306','00000000-0000-4000-8000-000000000306','Fixture hotel','ऋषिकेश','approved');
INSERT INTO public.hotel_rooms(id,hotel_id,room_type,total_inventory,price_per_night,active,max_adults,max_children,bed_type,air_conditioned,attached_bathroom,hot_water,gst_included,extra_bed_charge)
VALUES('00000000-0000-4000-8400-000000000306','00000000-0000-4000-8300-000000000306','double',1,1500,false,2,1,'double',true,true,true,true,0);
DO $$DECLARE n integer; path text;BEGIN
 FOR n IN 1..3 LOOP
 path:='00000000-0000-4000-8000-000000000306/00000000-0000-4000-8300-000000000306/fixture-photo-'||n||'.jpg';
 INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('hotel-images',path,'00000000-0000-4000-8000-000000000306','{"mimetype":"image/jpeg","size":1024}'::jsonb);
 INSERT INTO public.hotel_images(hotel_id,owner_id,room_id,storage_path,image_type,approval_status)
 VALUES('00000000-0000-4000-8300-000000000306','00000000-0000-4000-8000-000000000306','00000000-0000-4000-8400-000000000306',path,'room','approved');
 END LOOP;
 UPDATE public.hotel_rooms SET active=true WHERE id='00000000-0000-4000-8400-000000000306';
END$$;
SET LOCAL ROLE authenticated;
DO $$DECLARE group_id uuid; day date:=(now() at time zone 'Asia/Kolkata')::date;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000304',true);
 BEGIN
 PERFORM public.create_hotel_booking('00000000-0000-4000-8300-000000000306',day,day+1,4,'pay_at_hotel','[{"room_id":"00000000-0000-4000-8400-000000000306","quantity":1,"guests":4}]'::jsonb);
 RAISE EXCEPTION 'over-capacity hotel booking accepted';EXCEPTION WHEN raise_exception THEN IF SQLERRM='over-capacity hotel booking accepted' THEN RAISE;END IF; END;
 group_id:=public.create_hotel_booking('00000000-0000-4000-8300-000000000306',day,day+1,2,'pay_at_hotel','[{"room_id":"00000000-0000-4000-8400-000000000306","quantity":1,"guests":2}]'::jsonb);
 PERFORM set_config('dsafar.fixture.hotel_group',group_id::text,true);
 BEGIN
 PERFORM public.create_hotel_booking('00000000-0000-4000-8300-000000000306',day,day+1,2,'pay_at_hotel','[{"room_id":"00000000-0000-4000-8400-000000000306","quantity":1,"guests":2}]'::jsonb);
 RAISE EXCEPTION 'double hotel inventory booking accepted';EXCEPTION WHEN raise_exception THEN IF SQLERRM='double hotel inventory booking accepted' THEN RAISE;END IF; END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000306',true);
 IF NOT public.hotel_owner_confirm_booking(group_id) THEN RAISE EXCEPTION 'hotel confirmation failed';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE service_role;
DO $$BEGIN
 IF public.service_generate_hotel_checkin_otp(current_setting('dsafar.fixture.hotel_group')::uuid,'00000000-0000-4000-8000-000000000304',repeat('a',64))<>'generated' THEN RAISE EXCEPTION 'Hotel OTP not generated';END IF;
 IF public.service_generate_hotel_checkin_otp(current_setting('dsafar.fixture.hotel_group')::uuid,'00000000-0000-4000-8000-000000000304',repeat('b',64))<>'cooldown' THEN RAISE EXCEPTION 'Hotel cooldown failed';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
DO $$DECLARE r jsonb;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 r:=public.hotel_owner_verify_checkin_otp(current_setting('dsafar.fixture.hotel_group')::uuid,repeat('a',64));IF r->>'code'<>'forbidden' THEN RAISE EXCEPTION 'Hotel non-owner OTP allowed';END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000306',true);
 r:=public.hotel_owner_verify_checkin_otp(current_setting('dsafar.fixture.hotel_group')::uuid,repeat('a',64));IF r->>'ok'<>'true' THEN RAISE EXCEPTION 'Hotel OTP failed: %',r;END IF;
 r:=public.hotel_owner_verify_checkin_otp(current_setting('dsafar.fixture.hotel_group')::uuid,repeat('a',64));IF r->>'code'<>'otp_already_used' THEN RAISE EXCEPTION 'Hotel replay accepted';END IF;
END$$;
RESET ROLE;
-- Sedan must be eligible for Sharing; a trip already started before leave.
INSERT INTO public.vehicle_seat_layouts(vehicle_id,seat_code,seat_zone,row_number,position_label,is_admin_approved)
SELECT '00000000-0000-4000-8100-000000000302','F'||n,CASE WHEN n=1 THEN 'front' ELSE 'rear' END,CASE WHEN n=1 THEN 1 ELSE 2 END,'Fixture seat '||n,true FROM generate_series(1,4) n;
INSERT INTO public.shared_taxi_trips(id,driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,fare_per_seat,total_route_fare,fare_cutoff_at,status)
VALUES('00000000-0000-4000-8500-000000000302','00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','ऋषिकुल','ऋषिकेश',now()-interval '10 minutes',4,4,200,800,now()-interval '20 minutes','started');
INSERT INTO public.parcel_bookings(id,customer_id,pickup,drop_location,parcel_details,status,shared_trip_id,assigned_driver_id,assigned_vehicle_id,assigned_route_type,assigned_route_id)
VALUES('00000000-0000-4000-8600-000000000304','00000000-0000-4000-8000-000000000304','ऋषिकुल','ऋषिकेश','{"sender_phone":"6000000304","receiver_phone":"6000000305","description":"Rollback fixture"}','accepted','00000000-0000-4000-8500-000000000302','00000000-0000-4000-8000-000000000302','00000000-0000-4000-8100-000000000302','sharing','00000000-0000-4000-8500-000000000302');
SET LOCAL ROLE service_role;
DO $$BEGIN
 IF public.service_generate_parcel_handover_otp('00000000-0000-4000-8600-000000000304','pickup','00000000-0000-4000-8000-000000000302',repeat('a',64))<>'forbidden' THEN RAISE EXCEPTION 'driver generated parcel OTP';END IF;
 IF public.service_generate_parcel_handover_otp('00000000-0000-4000-8600-000000000304','pickup','00000000-0000-4000-8000-000000000305',repeat('a',64))<>'forbidden' THEN RAISE EXCEPTION 'receiver generated sender code';END IF;
 IF public.service_generate_parcel_handover_otp('00000000-0000-4000-8600-000000000304','pickup','00000000-0000-4000-8000-000000000304',repeat('a',64))<>'generated' THEN RAISE EXCEPTION 'pickup OTP not generated';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
DO $$DECLARE r jsonb;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000304',true);
 IF NOT EXISTS(SELECT 1 FROM public.list_my_parcel_handover_codes() q WHERE q.booking_id='00000000-0000-4000-8600-000000000304' AND q.challenge_type='pickup') THEN RAISE EXCEPTION 'sender parcel not visible';END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000302',true);
 r:=public.driver_verify_parcel_otp('00000000-0000-4000-8600-000000000304','pickup',repeat('a',64),null,null);IF r->>'parcel_status'<>'picked_up' THEN RAISE EXCEPTION 'parcel pickup failed: %',r;END IF;
 PERFORM public.driver_set_parcel_in_transit('00000000-0000-4000-8600-000000000304');
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 IF NOT EXISTS(SELECT 1 FROM public.list_my_parcel_handover_codes() q WHERE q.booking_id='00000000-0000-4000-8600-000000000304' AND q.challenge_type='delivery') THEN RAISE EXCEPTION 'receiver parcel not visible';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE service_role;
DO $$BEGIN IF public.service_generate_parcel_handover_otp('00000000-0000-4000-8600-000000000304','delivery','00000000-0000-4000-8000-000000000305',repeat('b',64))<>'generated' THEN RAISE EXCEPTION 'delivery OTP not generated';END IF;END$$;
RESET ROLE;
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES
('parcel-private','00000000-0000-4000-8000-000000000302/parcel-delivery-00000000-0000-4000-8600-000000000304-fixture.jpg','00000000-0000-4000-8000-000000000302','{"mimetype":"image/jpeg","size":1024}'::jsonb),
('parcel-private','00000000-0000-4000-8000-000000000302/parcel-signature-00000000-0000-4000-8600-000000000304-fixture.jpg','00000000-0000-4000-8000-000000000302','{"mimetype":"image/jpeg","size":1024}'::jsonb);
SET LOCAL ROLE authenticated;
DO $$DECLARE r jsonb; a uuid; b uuid;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000302',true);
 r:=public.driver_verify_parcel_otp('00000000-0000-4000-8600-000000000304','delivery',repeat('b',64),null,null);IF r->>'code'<>'delivery_proof_required' THEN RAISE EXCEPTION 'delivery proof bypass';END IF;
 r:=public.driver_verify_parcel_otp('00000000-0000-4000-8600-000000000304','delivery',repeat('b',64),'00000000-0000-4000-8000-000000000302/parcel-delivery-00000000-0000-4000-8600-000000000304-fixture.jpg','00000000-0000-4000-8000-000000000302/parcel-signature-00000000-0000-4000-8600-000000000304-fixture.jpg');IF r->>'parcel_status'<>'delivered' THEN RAISE EXCEPTION 'Parcel delivery failed: %',r;END IF;
 a:=public.create_driver_sos_incident('00000000-0000-4000-8500-000000000302',null,null,null,'Rollback drill only','00000000-0000-4000-8700-000000000302');
 b:=public.create_driver_sos_incident('00000000-0000-4000-8500-000000000302',null,null,null,'Rollback drill only','00000000-0000-4000-8700-000000000302');
 IF a IS NULL OR a IS DISTINCT FROM b THEN RAISE EXCEPTION 'SOS idempotency failed';END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000305',true);
 BEGIN PERFORM public.create_driver_sos_incident('00000000-0000-4000-8500-000000000302',null,null,null,'Rollback unauthorized','00000000-0000-4000-8700-000000000305');RAISE EXCEPTION 'Unauthorized SOS accepted';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
END$$;
RESET ROLE;
DO $$BEGIN IF NOT EXISTS(SELECT 1 FROM public.parcel_bookings WHERE id='00000000-0000-4000-8600-000000000304' AND status='delivered') THEN RAISE EXCEPTION 'Parcel final status missing';END IF;
IF (SELECT count(*) FROM public.sos_incidents WHERE trip_id='00000000-0000-4000-8500-000000000302')<>1 THEN RAISE EXCEPTION 'SOS duplicate record';END IF;END$$;

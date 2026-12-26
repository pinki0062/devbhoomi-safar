-- Synthetic fixture only inside actual Staging rollback. No external provider calls.
DO $$BEGIN IF EXISTS(SELECT 1 FROM public.device_push_tokens) THEN RAISE EXCEPTION 'Require no push tokens for isolated fixture'; END IF; END$$;
INSERT INTO auth.users(id,aud,role,phone,phone_confirmed_at)
SELECT ('00000000-0000-4000-8920-000000000'||i)::uuid,'authenticated','authenticated','916000000'||i,now() FROM generate_series(801,804)i;
INSERT INTO public.profiles(id,phone,full_name,account_status)
SELECT id,right(phone,10),'Parcel rollback fixture','active' FROM auth.users WHERE id::text LIKE '00000000-0000-4000-8920-00000000080%';
INSERT INTO public.admin_accounts(user_id,admin_level) VALUES('00000000-0000-4000-8920-000000000801','owner');
INSERT INTO public.user_roles(user_id,role) VALUES('00000000-0000-4000-8920-000000000802','driver'),('00000000-0000-4000-8920-000000000803','customer'),('00000000-0000-4000-8920-000000000804','customer');
INSERT INTO public.partner_self_declarations(user_id,partner_type,document_version,language,document_snapshot)
SELECT '00000000-0000-4000-8920-000000000802',d.partner_type,d.version,'hi',to_jsonb(d) FROM public.partner_declaration_documents d WHERE d.active AND d.partner_type='driver';
INSERT INTO public.driver_profiles(user_id) VALUES('00000000-0000-4000-8920-000000000802');
INSERT INTO public.vehicles(id,driver_id,owner_id,category,registration_number,seats,rto_fare_category)
VALUES('00000000-0000-4000-8921-000000000802','00000000-0000-4000-8920-000000000802','00000000-0000-4000-8920-000000000802','sedan','QAPARCEL802',4,'sadharan');
DO $$DECLARE uid uuid:='00000000-0000-4000-8920-000000000802';vid uuid:='00000000-0000-4000-8921-000000000802';typ text;path text;BEGIN
 PERFORM set_config('request.jwt.claim.sub',uid::text,true);
 FOREACH typ IN ARRAY ARRAY['identity','license','live_photo','rc','pollution','insurance','fitness','permit'] LOOP
 path:=uid::text||'/fixture-'||typ||'.jpg';
 INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('driver-documents',path,uid::text,'{"mimetype":"image/jpeg","size":1024}'::jsonb);
 INSERT INTO public.driver_documents(driver_id,vehicle_id,document_type,storage_path,review_status,expires_at)
 VALUES(uid,CASE WHEN typ IN ('rc','pollution','insurance','fitness','permit') THEN vid ELSE NULL END,typ,path,'approved',CASE WHEN typ IN ('license','pollution','insurance','fitness','permit') THEN current_date+365 ELSE NULL END);
 END LOOP;
 UPDATE public.vehicles SET rc_passenger_capacity=4,rc_capacity_verified=true,rc_capacity_verified_by='00000000-0000-4000-8920-000000000801',rc_capacity_verified_at=now(),active=true,verification_status='approved' WHERE id=vid;
 UPDATE public.driver_profiles SET verification_status='approved',online=true WHERE user_id=uid;
END$$;
INSERT INTO public.vehicle_seat_layouts(vehicle_id,seat_code,seat_zone,row_number,position_label,is_admin_approved)
SELECT '00000000-0000-4000-8921-000000000802','F'||n,CASE WHEN n=1 THEN 'front' ELSE 'rear' END,CASE WHEN n=1 THEN 1 ELSE 2 END,'Fixture seat '||n,true FROM generate_series(1,4)n;
INSERT INTO public.shared_taxi_trips(id,driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,fare_per_seat,total_route_fare,fare_cutoff_at,status,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id)
VALUES('00000000-0000-4000-8922-000000000802','00000000-0000-4000-8920-000000000802','00000000-0000-4000-8921-000000000802','ऋषिकुल fixture only','Fixture Drop',now()+interval '5 hours',4,4,200,800,now()+interval '4 hours','scheduled',30,78,30.1,78.1,'fixture-pickup','fixture-drop');
-- Synthetic metadata for positive ownership check (not evidence of a real byte upload).
INSERT INTO storage.objects(bucket_id,name,owner_id,metadata)
VALUES('parcel-private','00000000-0000-4000-8920-000000000803/0-00000000000040008923000000000803.jpg','00000000-0000-4000-8920-000000000803','{"mimetype":"image/jpeg","size":1024}'::jsonb);
-- Check original direct INSERT ACL is still closed.
DO $$BEGIN IF has_table_privilege('authenticated','public.parcel_bookings','INSERT') OR has_function_privilege('anon','public.create_customer_parcel_booking(uuid,uuid,text,text,jsonb,text)','EXECUTE') THEN RAISE EXCEPTION 'Parcel security weakened';END IF;END$$;
SET LOCAL ROLE authenticated;
DO $$DECLARE bid uuid:='00000000-0000-4000-8923-000000000803';tid uuid:='00000000-0000-4000-8922-000000000802';b public.parcel_bookings%ROWTYPE;
 photo text:='00000000-0000-4000-8920-000000000803/0-00000000000040008923000000000803.jpg';
 d jsonb:='{"description":"Fixture parcel","sender_name":"Fixture sender","sender_phone":"6000000803","receiver_name":"Fixture recipient","receiver_phone":"6000000804","weight_kg":2,"size":"Packing only"}'::jsonb;
BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000803',true);
 BEGIN PERFORM public.create_customer_parcel_booking(bid,tid,'Wrong pickup','Fixture Drop',d,NULL);RAISE EXCEPTION 'wrong route allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='wrong route allowed' THEN RAISE; END IF;END;
 BEGIN PERFORM public.create_customer_parcel_booking(bid,tid,'ऋषिकुल fixture only','Fixture Drop',d||'{"length":10}'::jsonb,NULL);RAISE EXCEPTION 'dimensions allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='dimensions allowed' THEN RAISE; END IF;END;
 BEGIN PERFORM public.create_customer_parcel_booking(bid,tid,'ऋषिकुल fixture only','Fixture Drop',d,'foreign/invalid.jpg');RAISE EXCEPTION 'unowned photo allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='unowned photo allowed' THEN RAISE; END IF;END;
 b:=public.create_customer_parcel_booking(bid,tid,'ऋषिकुल fixture only','Fixture Drop',d,photo);
 IF b.status<>'pending' OR b.quoted_price IS NOT NULL OR b.assigned_driver_id IS NOT NULL OR b.pickup_latitude<>30 OR b.parcel_details?'length' OR b.parcel_details->>'photo_path'<>photo THEN RAISE EXCEPTION 'invalid server snapshot';END IF;
 b:=public.create_customer_parcel_booking(bid,tid,'ऋषिकुल fixture only','Fixture Drop',d,photo);
 IF (SELECT count(*) FROM public.parcel_bookings WHERE id=bid)<>1 THEN RAISE EXCEPTION 'duplicate booking';END IF;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000804',true);
 BEGIN PERFORM public.create_customer_parcel_booking(bid,tid,'ऋषिकुल fixture only','Fixture Drop',d,NULL);RAISE EXCEPTION 'other customer replay accepted';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 BEGIN PERFORM public.customer_cancel_pending_parcel(bid);RAISE EXCEPTION 'unrelated customer cancelled';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000803',true);
 IF NOT public.customer_cancel_pending_parcel(bid) OR NOT public.customer_cancel_pending_parcel(bid) THEN RAISE EXCEPTION 'cancel failed';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parcel_bookings WHERE id=bid AND status='cancelled') THEN RAISE EXCEPTION 'cancel status missing'; END IF;
END$$;
RESET ROLE;
SELECT 'PASS: secure customer create, exact scheduled route, no dimensions, private photo, idempotency, cross-customer denial, pending cancellation' AS parcel_qa;

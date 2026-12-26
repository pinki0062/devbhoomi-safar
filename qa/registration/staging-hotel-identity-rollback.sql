-- Execute ONLY in isolated Staging within BEGIN/ROLLBACK. Synthetic rows, never actual documents.
DO $$BEGIN IF EXISTS(SELECT 1 FROM public.device_push_tokens) THEN RAISE EXCEPTION 'Fixture requires no push devices'; END IF; END$$;
INSERT INTO auth.users(id,aud,role,phone,phone_confirmed_at) VALUES
('00000000-0000-4000-8900-000000000601','authenticated','authenticated','916000000601',now()),
('00000000-0000-4000-8900-000000000602','authenticated','authenticated','916000000602',now()),
('00000000-0000-4000-8900-000000000603','authenticated','authenticated','916000000603',now());
INSERT INTO public.profiles(id,phone,full_name,account_status)
SELECT id,right(phone,10),'Registration rollback fixture','active' FROM auth.users WHERE id::text LIKE '00000000-0000-4000-8900-00000000060%';
INSERT INTO public.admin_accounts(user_id,admin_level) VALUES('00000000-0000-4000-8900-000000000601','owner');
INSERT INTO public.user_roles(user_id,role) VALUES ('00000000-0000-4000-8900-000000000602','hotel_owner'),('00000000-0000-4000-8900-000000000603','customer');
INSERT INTO public.partner_self_declarations(user_id,partner_type,document_version,language,document_snapshot)
SELECT '00000000-0000-4000-8900-000000000602',d.partner_type,d.version,'hi',to_jsonb(d) FROM public.partner_declaration_documents d WHERE d.active AND d.partner_type='hotel_owner';
INSERT INTO public.hotels(id,owner_id,name,address,approval_status)
VALUES('00000000-0000-4000-8901-000000000602','00000000-0000-4000-8900-000000000602','Rollback only hotel','Fixture address','pending');
SET LOCAL ROLE authenticated;
DO $$BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000601',true);
 BEGIN UPDATE public.hotels SET approval_status='approved' WHERE id='00000000-0000-4000-8901-000000000602'; RAISE EXCEPTION 'unsafe direct approval'; EXCEPTION WHEN check_violation THEN NULL; END;
END$$;
RESET ROLE;
DO $$DECLARE uid uuid:='00000000-0000-4000-8900-000000000602'; hid uuid:='00000000-0000-4000-8901-000000000602'; typ text; path text;BEGIN
 PERFORM set_config('request.jwt.claim.sub',uid::text,true);
 FOREACH typ IN ARRAY ARRAY['aadhaar','live_photo'] LOOP
  path:=uid::text||'/'||hid::text||'/fixture-'||typ||'.jpg';
  INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('hotel-documents',path,uid::text,'{"mimetype":"image/jpeg","size":1024}'::jsonb);
  INSERT INTO public.hotel_documents(hotel_id,owner_id,document_type,storage_path,review_status)
  VALUES(hid,uid,typ,path,CASE WHEN typ='aadhaar' THEN 'approved' ELSE 'pending' END);
 END LOOP;
END$$;
SET LOCAL ROLE authenticated;
DO $$BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000601',true);
 BEGIN UPDATE public.hotels SET approval_status='approved' WHERE id='00000000-0000-4000-8901-000000000602'; RAISE EXCEPTION 'pending live photo allowed'; EXCEPTION WHEN check_violation THEN NULL; END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000603',true);
 IF EXISTS(SELECT 1 FROM public.hotel_documents WHERE hotel_id='00000000-0000-4000-8901-000000000602') THEN RAISE EXCEPTION 'private documents exposed'; END IF;
 BEGIN PERFORM public.admin_set_hotel_status('00000000-0000-4000-8901-000000000602','approved'); RAISE EXCEPTION 'customer approved hotel'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='customer approved hotel' THEN RAISE;END IF;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000601',true);
 UPDATE public.hotel_documents SET review_status='approved' WHERE hotel_id='00000000-0000-4000-8901-000000000602' AND document_type='live_photo';
 BEGIN UPDATE public.hotels SET approval_status='approved' WHERE id='00000000-0000-4000-8901-000000000602'; RAISE EXCEPTION 'direct update bypassed photo/room gate'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN PERFORM public.admin_set_hotel_status('00000000-0000-4000-8901-000000000602','approved'); RAISE EXCEPTION 'old photo/room gate bypassed'; EXCEPTION WHEN raise_exception THEN IF SQLERRM='old photo/room gate bypassed' THEN RAISE;END IF;END;
END$$;
RESET ROLE;
INSERT INTO public.hotel_rooms(id,hotel_id,room_type,total_inventory,price_per_night,active,max_adults,max_children,bed_type,air_conditioned,attached_bathroom,hot_water,gst_included,extra_bed_charge)
VALUES('00000000-0000-4000-8902-000000000602','00000000-0000-4000-8901-000000000602','double',1,1500,false,2,1,'double',true,true,true,true,0);
DO $$DECLARE n integer; path text; uid uuid:='00000000-0000-4000-8900-000000000602'; hid uuid:='00000000-0000-4000-8901-000000000602'; rid uuid:='00000000-0000-4000-8902-000000000602';BEGIN
 FOR n IN 1..3 LOOP
  path:=uid::text||'/'||hid::text||'/fixture-photo-'||n||'.jpg';
  INSERT INTO storage.objects(bucket_id,name,owner_id,metadata) VALUES('hotel-images',path,uid::text,'{"mimetype":"image/jpeg","size":1024}'::jsonb);
  INSERT INTO public.hotel_images(hotel_id,owner_id,room_id,storage_path,image_type,approval_status) VALUES(hid,uid,rid,path,'room','approved');
 END LOOP;
 UPDATE public.hotel_rooms SET active=true WHERE id=rid;
END$$;
SET LOCAL ROLE authenticated;
DO $$BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000601',true);
 IF NOT public.admin_set_hotel_status('00000000-0000-4000-8901-000000000602','approved') THEN RAISE EXCEPTION 'complete hotel approval failed'; END IF;
END$$;
RESET ROLE;
SELECT 'PASS: mandatory owner documents, pending photo denial, unrelated customer RLS and original room/photo approval checks' AS registration_qa;
-- Exercise actual customer booking, capacity hold, unauthorized cancellation,
-- pending cancellation and fresh inventory. No payment movement/provider call.
SET LOCAL ROLE authenticated;
DO $$DECLARE g uuid; day date:=(now() AT TIME ZONE 'Asia/Kolkata')::date+1;hid uuid:='00000000-0000-4000-8901-000000000602';rid uuid:='00000000-0000-4000-8902-000000000602';BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000603',true);
 g:=public.create_hotel_booking(hid,day,day+1,2,'pay_at_hotel',jsonb_build_array(jsonb_build_object('room_id',rid,'quantity',1,'guests',2)));
 PERFORM set_config('dsafar.fixture.hotel_cancel_group',g::text,true);
 BEGIN PERFORM public.create_hotel_booking(hid,day,day+1,2,'pay_at_hotel',jsonb_build_array(jsonb_build_object('room_id',rid,'quantity',1,'guests',2)));RAISE EXCEPTION 'duplicate inventory allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='duplicate inventory allowed' THEN RAISE;END IF;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000602',true);
 BEGIN PERFORM public.cancel_hotel_booking(g);RAISE EXCEPTION 'unrelated user cancelled hotel';EXCEPTION WHEN raise_exception THEN IF SQLERRM='unrelated user cancelled hotel' THEN RAISE;END IF;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8900-000000000603',true);
 IF NOT public.cancel_hotel_booking(g) THEN RAISE EXCEPTION 'customer cancellation failed';END IF;
 BEGIN PERFORM public.cancel_hotel_booking(g);RAISE EXCEPTION 'cancellation replay accepted';EXCEPTION WHEN raise_exception THEN IF SQLERRM='cancellation replay accepted' THEN RAISE;END IF;END;
END$$;
RESET ROLE;
DO $$DECLARE day date:=(now() AT TIME ZONE 'Asia/Kolkata')::date+1;BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.hotel_booking_groups WHERE id=current_setting('dsafar.fixture.hotel_cancel_group')::uuid AND booking_status='cancelled') THEN RAISE EXCEPTION 'cancelled status not saved';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.room_inventory WHERE room_id='00000000-0000-4000-8902-000000000602' AND stay_date=day AND available_count=1) THEN RAISE EXCEPTION 'availability was not restored';END IF;
END$$;
SELECT 'PASS: owner identity approval + customer hotel capacity, ownership, cancellation, replay and inventory restoration' AS registration_hotel_qa;

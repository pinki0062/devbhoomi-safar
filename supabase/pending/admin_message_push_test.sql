-- Staging-only synthetic rollback test. Never contact Expo/FCM from SQL.
BEGIN;
DO $$ BEGIN
 IF EXISTS (SELECT 1 FROM public.device_push_tokens) OR EXISTS (SELECT 1 FROM private.admin_message_push_queue) THEN
   RAISE EXCEPTION 'Isolated staging with zero existing devices/jobs required';
 END IF;
END $$;
INSERT INTO auth.users(id) SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid FROM generate_series(201,205) i;
INSERT INTO public.profiles(id,phone,account_status) SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,'0000000'||i,case when i=205 then 'blocked' else 'active' end FROM generate_series(201,205) i;
INSERT INTO public.admin_accounts(user_id,admin_level) VALUES('00000000-0000-4000-8000-000000000201','owner');
INSERT INTO public.user_roles(user_id,role) VALUES
('00000000-0000-4000-8000-000000000202','customer'),
('00000000-0000-4000-8000-000000000203','driver'),
('00000000-0000-4000-8000-000000000204','hotel_owner'),
('00000000-0000-4000-8000-000000000205','customer');
-- Fixture-only declarations, using the actual active versions; rollback at end.
INSERT INTO public.partner_self_declarations(user_id,partner_type,document_version,language,document_snapshot)
SELECT CASE d.partner_type WHEN 'driver' THEN '00000000-0000-4000-8000-000000000203'::uuid ELSE '00000000-0000-4000-8000-000000000204'::uuid END,d.partner_type,d.version,'hi',to_jsonb(d)
FROM public.partner_declaration_documents d WHERE d.active AND d.partner_type IN ('driver','hotel_owner');
INSERT INTO public.driver_profiles(user_id) VALUES('00000000-0000-4000-8000-000000000203');
INSERT INTO public.hotels(owner_id,name,address) VALUES('00000000-0000-4000-8000-000000000204','fixture hotel','fixture address');
INSERT INTO auth.sessions(id,user_id) SELECT ('10000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid FROM generate_series(202,205) i;
INSERT INTO auth.refresh_tokens(session_id,token,revoked) SELECT ('10000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,'fixture_admin_push_'||i,false FROM generate_series(202,205) i;
SET LOCAL ROLE authenticated;
DO $$
DECLARE i int; u uuid; s uuid;
BEGIN
 FOR i IN 202..205 LOOP
   u:=('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid;
   s:=('10000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid;
   PERFORM set_config('request.jwt.claim.sub',u::text,true);
   PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',s)::text,true);
   INSERT INTO public.device_push_tokens(user_id,expo_push_token,platform) VALUES(u,'ExpoPushToken[fixture_'||i||']','android');
 END LOOP;
END $$;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000201',true);
SELECT set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000201"}',true);
DO $$ BEGIN
 IF public.admin_send_partner_message('customer','0000000202','fixture push customer','fixture')<>1 THEN RAISE EXCEPTION 'customer RPC'; END IF;
 IF public.admin_send_partner_message('driver','0000000203','fixture push driver','fixture')<>1 THEN RAISE EXCEPTION 'driver RPC'; END IF;
 IF public.admin_send_partner_message('hotel','0000000204','fixture push hotel','fixture')<>1 THEN RAISE EXCEPTION 'hotel RPC'; END IF;
 IF public.admin_send_partner_message('all_customers','','fixture push broadcast customer','fixture')<1 THEN RAISE EXCEPTION 'customer broadcast RPC'; END IF;
 IF public.admin_send_partner_message('all_drivers','','fixture push broadcast driver','fixture')<1 THEN RAISE EXCEPTION 'driver broadcast RPC'; END IF;
 IF public.admin_send_partner_message('all_hotels','','fixture push broadcast hotel','fixture')<1 THEN RAISE EXCEPTION 'hotel broadcast RPC'; END IF;
END $$;
RESET ROLE;
-- Non-admin notification is never queued.
INSERT INTO public.notifications(user_id,title,body,entity_type) VALUES('00000000-0000-4000-8000-000000000202','fixture unrelated','fixture','taxi_booking');
DO $$ BEGIN
 IF (SELECT count(*) FROM private.admin_message_push_queue)<>6 THEN RAISE EXCEPTION 'expected exactly 6 addressed device jobs'; END IF;
 IF EXISTS (SELECT 1 FROM private.admin_message_push_queue q JOIN public.notifications n ON n.id=q.notification_id WHERE q.recipient_id<>n.user_id OR n.title='fixture unrelated') THEN RAISE EXCEPTION 'recipient isolation failed'; END IF;
 IF has_table_privilege('authenticated','private.admin_message_push_queue','SELECT') OR has_function_privilege('anon','public.dsafar_admin_message_push_claim(integer)','EXECUTE') OR has_function_privilege('authenticated','public.dsafar_admin_message_push_claim(integer)','EXECUTE') THEN RAISE EXCEPTION 'unsafe queue grants'; END IF;
END $$;
DO $$
DECLARE j jsonb; item jsonb; q record; n int:=0; token text;
BEGIN
 j:=public.dsafar_admin_message_push_claim(10);
 IF jsonb_array_length(j)<>3 THEN RAISE EXCEPTION 'expected one concurrent job per device'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(j) LOOP
  SELECT * INTO q FROM private.admin_message_push_queue WHERE id=(item->>'id')::uuid;
  token:=public.dsafar_admin_message_push_authorize(q.id,q.lease_id);
  IF token IS NULL OR token NOT IN ('ExpoPushToken[fixture_202]','ExpoPushToken[fixture_203]','ExpoPushToken[fixture_204]') THEN RAISE EXCEPTION 'wrong token'; END IF;
  IF q.recipient_id='00000000-0000-4000-8000-000000000203' THEN
    UPDATE auth.refresh_tokens SET revoked=true WHERE session_id=q.session_id;
    IF public.dsafar_admin_message_push_authorize(q.id,q.lease_id) IS NOT NULL THEN RAISE EXCEPTION 'revoked device accepted'; END IF;
    IF NOT public.dsafar_admin_message_push_finish(q.id,q.lease_id,'skipped',null,'not_authorized') THEN RAISE EXCEPTION 'skip transition'; END IF;
  ELSE
    IF NOT public.dsafar_admin_message_push_finish(q.id,q.lease_id,'ticketed','fixture-ticket-'||n,null) THEN RAISE EXCEPTION 'ticket transition'; END IF;
  END IF;
  n:=n+1;
 END LOOP;
 IF jsonb_array_length(public.dsafar_admin_message_push_claim(10))<>0 THEN RAISE EXCEPTION 'duplicate/overlapping claims'; END IF;
 UPDATE private.admin_message_push_queue SET next_attempt_at=now() WHERE status='ticketed';
 j:=public.dsafar_admin_message_push_claim(10);
 IF jsonb_array_length(j)<>2 OR EXISTS (SELECT 1 FROM jsonb_array_elements(j) x WHERE x->>'kind'<>'receipt') THEN RAISE EXCEPTION 'receipt claim'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(j) LOOP
  IF NOT public.dsafar_admin_message_push_finish((item->>'id')::uuid,(item->>'lease_id')::uuid,'provider_accepted',null,null) THEN RAISE EXCEPTION 'receipt transition'; END IF;
 END LOOP;
END $$;
ROLLBACK;
SELECT 'PASS: all six Admin audiences, per-device scope, unrelated exclusion, blocked/revoked device, one concurrent job, receipt, private grants, rollback' AS result;

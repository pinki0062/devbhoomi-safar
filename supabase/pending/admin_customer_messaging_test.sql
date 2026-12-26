-- Run manually on isolated staging only. All fixtures and messages are rolled back.
BEGIN;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.profiles p JOIN public.user_roles ur ON ur.user_id=p.id WHERE ur.role='customer' AND p.account_status='active' AND NOT EXISTS (SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=p.id)) THEN
    RAISE EXCEPTION 'Fixture broadcast test requires staging with no real eligible customers';
  END IF;
END $$;
INSERT INTO auth.users(id) SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid FROM generate_series(101,108) i;
INSERT INTO public.profiles(id,phone,account_status)
SELECT ('00000000-0000-4000-8000-'||lpad(i::text,12,'0'))::uuid,
CASE i WHEN 102 THEN '+910000000102' WHEN 105 THEN '+910000000104' ELSE '0000000'||i::text END,
CASE WHEN i=103 THEN 'blocked' ELSE 'active' END
FROM generate_series(101,108) i;
INSERT INTO public.user_roles(user_id,role)
SELECT id,'customer' FROM public.profiles WHERE id IN
('00000000-0000-4000-8000-000000000101','00000000-0000-4000-8000-000000000102','00000000-0000-4000-8000-000000000103','00000000-0000-4000-8000-000000000104','00000000-0000-4000-8000-000000000105','00000000-0000-4000-8000-000000000107');
INSERT INTO public.admin_accounts(user_id,admin_level,permission_set) VALUES
('00000000-0000-4000-8000-000000000107','owner','[]'),
('00000000-0000-4000-8000-000000000108','operator','["partner_messaging"]');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000107',true);
DO $$
BEGIN
  IF public.admin_send_partner_message('customer','0000000102','fixture customer private','fixture') <> 1 THEN RAISE EXCEPTION 'single target failed'; END IF;
  BEGIN
    PERFORM public.admin_send_partner_message('customer','0000000104','fixture ambiguous','fixture');
    RAISE EXCEPTION 'ambiguous target accepted';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'Multiple matching Customer accounts; message not sent' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM public.admin_send_partner_message('customer','0000000103','fixture blocked','fixture');
    RAISE EXCEPTION 'blocked target accepted';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'Matching active registered Customer not found' THEN RAISE; END IF;
  END;
  IF public.admin_send_partner_message('all_customers','','fixture customer broadcast','fixture') <> 4 THEN RAISE EXCEPTION 'broadcast target count failed'; END IF;
END $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000108',true);
DO $$
BEGIN
  BEGIN
    PERFORM public.admin_send_partner_message('all_customers','','fixture forbidden','fixture');
    RAISE EXCEPTION 'operator accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
SELECT set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000101',true);
DO $$
BEGIN
  BEGIN
    PERFORM public.admin_send_partner_message('customer','0000000102','fixture forbidden','fixture');
    RAISE EXCEPTION 'customer accepted';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM <> 'Partner messaging permission required' THEN RAISE; END IF;
  END;
  IF (SELECT count(*) FROM public.notifications WHERE title LIKE 'fixture customer%') <> 1 THEN RAISE EXCEPTION 'customer inbox isolation failed'; END IF;
END $$;
RESET ROLE;
DO $$
BEGIN
  IF (SELECT count(*) FROM public.notifications WHERE title='fixture customer private' AND user_id='00000000-0000-4000-8000-000000000102')<>1 THEN RAISE EXCEPTION 'private notification incorrect'; END IF;
  IF (SELECT count(*) FROM public.notifications WHERE title LIKE 'fixture customer%')<>5 THEN RAISE EXCEPTION 'notification totals incorrect'; END IF;
  IF EXISTS(SELECT 1 FROM public.notifications WHERE title LIKE 'fixture customer%' AND user_id NOT IN ('00000000-0000-4000-8000-000000000101','00000000-0000-4000-8000-000000000102','00000000-0000-4000-8000-000000000104','00000000-0000-4000-8000-000000000105')) THEN RAISE EXCEPTION 'unexpected recipient'; END IF;
  IF (SELECT count(*) FROM public.audit_logs WHERE actor_id='00000000-0000-4000-8000-000000000107' AND action='admin_customer_message_sent')<>2 THEN RAISE EXCEPTION 'audit missing'; END IF;
END $$;
ROLLBACK;
SELECT 'PASS: private, broadcast, duplicate phone, blocked account, owner-only access, RLS isolation, audit, rollback' AS result;

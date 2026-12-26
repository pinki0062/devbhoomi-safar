-- Staging rollback only: existing service-role SQL logic, not a real provider call or SIM login.
INSERT INTO auth.users(id,aud,role,phone,phone_confirmed_at) VALUES
('00000000-0000-4000-8910-000000000701','authenticated','authenticated','916000000701',now()),
('00000000-0000-4000-8910-000000000702','authenticated','authenticated','916000000702',now());
INSERT INTO public.profiles(id,phone,full_name,account_status) SELECT id,right(phone,10),'OTP rollback fixture','active' FROM auth.users WHERE id IN ('00000000-0000-4000-8910-000000000701','00000000-0000-4000-8910-000000000702');
INSERT INTO public.admin_accounts(user_id,admin_level) VALUES('00000000-0000-4000-8910-000000000702','owner');
INSERT INTO public.nacaller_verifications(request_id,phone,method,expires_at,status,request_nonce_hash) VALUES
('qa-rollback-nonce-701','6000000701','missed_call',now()+interval '5 minutes','pending',repeat('a',64)),
('qa-rollback-expired-701','6000000701','missed_call',now()-interval '1 minute','pending',repeat('a',64));
DO $$BEGIN
 IF has_function_privilege('anon','public.service_consume_missed_call_nonce(text,text,text)','EXECUTE') OR
    has_function_privilege('authenticated','public.service_start_mobile_repeat(text,text,uuid,text)','EXECUTE') OR
    has_function_privilege('authenticated','public.service_consume_mobile_repeat(text,text,uuid,text)','EXECUTE')
 THEN RAISE EXCEPTION 'mobile OTP internal RPC exposed'; END IF;
END$$;
SET LOCAL ROLE service_role;
DO $$DECLARE v jsonb;id uuid:='00000000-0000-4000-8911-000000000701';i integer;BEGIN
 IF public.service_consume_missed_call_nonce('qa-rollback-nonce-701','6000000701',repeat('b',64)) THEN RAISE EXCEPTION 'wrong nonce succeeded'; END IF;
 IF public.service_consume_missed_call_nonce('qa-rollback-expired-701','6000000701',repeat('a',64)) THEN RAISE EXCEPTION 'expired nonce succeeded'; END IF;
 IF NOT public.service_consume_missed_call_nonce('qa-rollback-nonce-701','6000000701',repeat('a',64)) THEN RAISE EXCEPTION 'valid nonce rejected'; END IF;
 IF public.service_consume_missed_call_nonce('qa-rollback-nonce-701','6000000701',repeat('a',64)) THEN RAISE EXCEPTION 'nonce replay accepted'; END IF;
 IF NOT public.service_enroll_mobile_login_device('00000000-0000-4000-8910-000000000701','6000000701',repeat('c',64)) THEN RAISE EXCEPTION 'device enrolment failed';END IF;
 IF public.service_enroll_mobile_login_device('00000000-0000-4000-8910-000000000702','6000000702',repeat('d',64)) THEN RAISE EXCEPTION 'admin mobile enrollment accepted';END IF;
 IF public.service_start_mobile_repeat('6000000701',repeat('d',64),id,repeat('e',64))<>'missed_call_required' THEN RAISE EXCEPTION 'unverified device accepted';END IF;
 IF public.service_start_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64))<>'generated' THEN RAISE EXCEPTION 'repeat OTP generation failed'; END IF;
 IF public.service_start_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64))<>'cooldown' THEN RAISE EXCEPTION 'cooldown missing'; END IF;
 FOR i IN 1..5 LOOP
  v:=public.service_consume_mobile_repeat('6000000701',repeat('c',64),id,repeat('f',64));
  IF v->>'code'<>'incorrect' OR (v->>'attempts_remaining')::int<>5-i THEN RAISE EXCEPTION 'wrong-attempt bound failed: %',v->>'code';END IF;
 END LOOP;
 v:=public.service_consume_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64));
 IF v->>'code'<>'attempt_limit' THEN RAISE EXCEPTION 'attempt limit bypass';END IF;
END$$;
RESET ROLE;
UPDATE private.mobile_login_challenges SET issued_at=now()-interval '2 minutes' WHERE device_hash=repeat('c',64);
SET LOCAL ROLE service_role;
DO $$DECLARE v jsonb;id uuid:='00000000-0000-4000-8911-000000000702';BEGIN
 IF public.service_start_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64))<>'generated' THEN RAISE EXCEPTION 'repeat regeneration failed';END IF;
 v:=public.service_consume_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64));
 IF v->>'code'<>'verified' THEN RAISE EXCEPTION 'correct repeat OTP failed';END IF;
 v:=public.service_consume_mobile_repeat('6000000701',repeat('c',64),id,repeat('e',64));
 IF v->>'code'<>'expired' THEN RAISE EXCEPTION 'repeat OTP replay accepted';END IF;
END$$;
RESET ROLE;
UPDATE private.mobile_login_challenges SET issued_at=now()-interval '6 minutes',expires_at=now()-interval '1 minute',used_at=NULL WHERE device_hash=repeat('c',64);
SET LOCAL ROLE service_role;
DO $$DECLARE v jsonb;BEGIN
 v:=public.service_consume_mobile_repeat('6000000701',repeat('c',64),'00000000-0000-4000-8911-000000000702',repeat('e',64));
 IF v->>'code'<>'expired' THEN RAISE EXCEPTION 'expired repeat OTP accepted';END IF;
END$$;
RESET ROLE;
SELECT 'PASS: service ACL, missed-call nonce binding/expiry/replay, device binding, admin exclusion, repeat cooldown, five attempts, correct OTP, expiry and replay' AS otp_qa;

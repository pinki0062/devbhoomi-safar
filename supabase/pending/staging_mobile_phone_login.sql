-- Staging only. Device-bound repeat login, never an OTP returned by phone number alone.
ALTER TABLE public.nacaller_verifications ADD COLUMN IF NOT EXISTS request_nonce_hash text;
CREATE TABLE IF NOT EXISTS private.mobile_login_devices(
  secret_hash text PRIMARY KEY CHECK(secret_hash ~ '^[0-9a-f]{64}$'),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  phone text NOT NULL CHECK(phone ~ '^[6-9][0-9]{9}$'),
  enrolled_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL DEFAULT now()+interval '90 days'
);
CREATE INDEX IF NOT EXISTS mobile_login_devices_user_idx ON private.mobile_login_devices(user_id);
CREATE TABLE IF NOT EXISTS private.mobile_login_challenges(
  device_hash text PRIMARY KEY REFERENCES private.mobile_login_devices(secret_hash) ON DELETE CASCADE,
  challenge_id uuid NOT NULL UNIQUE,
  code_hash text NOT NULL CHECK(code_hash ~ '^[0-9a-f]{64}$'),
  issued_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  attempts integer NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5),
  used_at timestamptz
);
ALTER TABLE private.mobile_login_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.mobile_login_challenges ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.mobile_login_devices,private.mobile_login_challenges FROM PUBLIC,anon,authenticated;
-- Only confirmed Auth identities, never user-editable profile phone numbers.
CREATE OR REPLACE FUNCTION public.service_mobile_login_account(p_phone text)
RETURNS TABLE(user_id uuid,email text,confirmed_email boolean,is_admin boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
SELECT u.id,u.email::text,u.email_confirmed_at IS NOT NULL,
  (EXISTS(SELECT 1 FROM public.admin_accounts a WHERE a.user_id=u.id AND a.active)
   OR EXISTS(SELECT 1 FROM public.user_roles r WHERE r.user_id=u.id AND r.role='admin'))
FROM auth.users u
WHERE p_phone ~ '^[6-9][0-9]{9}$' AND u.phone_confirmed_at IS NOT NULL
AND regexp_replace(coalesce(u.phone,''),'[^0-9]','','g') IN (p_phone,'91'||p_phone)
LIMIT 2
$$;
CREATE OR REPLACE FUNCTION public.service_consume_missed_call_nonce(p_request_id text,p_phone text,p_nonce_hash text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 UPDATE public.nacaller_verifications SET used_at=now(),status='verified'
 WHERE request_id=p_request_id AND phone=p_phone AND method='missed_call'
 AND request_nonce_hash=p_nonce_hash AND used_at IS NULL AND expires_at>now()
 AND status IN ('pending','verified');
 RETURN FOUND;
END $$;
CREATE OR REPLACE FUNCTION public.service_enroll_mobile_login_device(p_user_id uuid,p_phone text,p_device_hash text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.service_mobile_login_account(p_phone) a WHERE a.user_id=p_user_id AND NOT a.is_admin) THEN RETURN false; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('login-device:'||p_user_id::text,0));
 DELETE FROM private.mobile_login_devices WHERE user_id=p_user_id AND expires_at<=now();
 -- A newly verified enrolment explicitly replaces older device credentials.
 DELETE FROM private.mobile_login_devices WHERE user_id=p_user_id;
 INSERT INTO private.mobile_login_devices(secret_hash,user_id,phone) VALUES(p_device_hash,p_user_id,p_phone);
 RETURN true;
END $$;
CREATE OR REPLACE FUNCTION public.service_start_mobile_repeat(p_phone text,p_device_hash text,p_challenge_id uuid,p_code_hash text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d private.mobile_login_devices%ROWTYPE; saved uuid;
BEGIN
 SELECT * INTO d FROM private.mobile_login_devices WHERE secret_hash=p_device_hash AND phone=p_phone AND expires_at>now() FOR UPDATE;
 IF NOT FOUND THEN RETURN 'missed_call_required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.service_mobile_login_account(p_phone) a WHERE a.user_id=d.user_id AND NOT a.is_admin) THEN RETURN 'missed_call_required'; END IF;
 INSERT INTO private.mobile_login_challenges AS c(device_hash,challenge_id,code_hash,expires_at)
 VALUES(d.secret_hash,p_challenge_id,p_code_hash,now()+interval '5 minutes')
 ON CONFLICT(device_hash) DO UPDATE SET challenge_id=excluded.challenge_id,code_hash=excluded.code_hash,
 issued_at=now(),expires_at=excluded.expires_at,attempts=0,used_at=NULL
 WHERE c.issued_at<=now()-interval '60 seconds'
 RETURNING challenge_id INTO saved;
 IF saved IS NULL THEN RETURN 'cooldown'; END IF;
 RETURN 'generated';
END $$;
CREATE OR REPLACE FUNCTION public.service_consume_mobile_repeat(p_phone text,p_device_hash text,p_challenge_id uuid,p_code_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d private.mobile_login_devices%ROWTYPE; c private.mobile_login_challenges%ROWTYPE;
BEGIN
 SELECT * INTO d FROM private.mobile_login_devices WHERE secret_hash=p_device_hash AND phone=p_phone AND expires_at>now() FOR UPDATE;
 IF NOT FOUND THEN RETURN jsonb_build_object('code','missed_call_required'); END IF;
 IF NOT EXISTS(SELECT 1 FROM public.service_mobile_login_account(p_phone) a WHERE a.user_id=d.user_id AND NOT a.is_admin) THEN RETURN jsonb_build_object('code','missed_call_required'); END IF;
 SELECT * INTO c FROM private.mobile_login_challenges WHERE device_hash=d.secret_hash AND challenge_id=p_challenge_id FOR UPDATE;
 IF NOT FOUND OR c.used_at IS NOT NULL OR c.expires_at<=now() THEN RETURN jsonb_build_object('code','expired'); END IF;
 IF c.attempts>=5 THEN RETURN jsonb_build_object('code','attempt_limit'); END IF;
 IF c.code_hash IS DISTINCT FROM p_code_hash THEN
 UPDATE private.mobile_login_challenges SET attempts=attempts+1 WHERE device_hash=d.secret_hash;
 RETURN jsonb_build_object('code','incorrect','attempts_remaining',4-c.attempts);
 END IF;
 UPDATE private.mobile_login_challenges SET used_at=now() WHERE device_hash=d.secret_hash;
 RETURN jsonb_build_object('code','verified','user_id',d.user_id);
END $$;
REVOKE ALL ON FUNCTION public.service_mobile_login_account(text),public.service_consume_missed_call_nonce(text,text,text),public.service_enroll_mobile_login_device(uuid,text,text),public.service_start_mobile_repeat(text,text,uuid,text),public.service_consume_mobile_repeat(text,text,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.service_mobile_login_account(text),public.service_consume_missed_call_nonce(text,text,text),public.service_enroll_mobile_login_device(uuid,text,text),public.service_start_mobile_repeat(text,text,uuid,text),public.service_consume_mobile_repeat(text,text,uuid,text) TO service_role;
ALTER TABLE public.otp_verification_events DROP CONSTRAINT otp_verification_events_method_check;
ALTER TABLE public.otp_verification_events ADD CONSTRAINT otp_verification_events_method_check CHECK(method IN ('missed_call','voice','sms','unknown','app_generated'));
CREATE OR REPLACE FUNCTION public.service_mobile_login_audit(p_phone_hash text,p_method text,p_event text,p_provider_status integer)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_phone_hash IS NULL OR p_phone_hash !~ '^[a-f0-9]{64}$' OR p_method NOT IN ('missed_call','app_generated') THEN RAISE EXCEPTION 'invalid audit'; END IF;
 INSERT INTO public.otp_verification_events(phone_hash,method,event_type,provider_status)
 VALUES(p_phone_hash,p_method,p_event,p_provider_status);
END $$;
REVOKE ALL ON FUNCTION public.service_mobile_login_audit(text,text,text,integer) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.service_mobile_login_audit(text,text,text,integer) TO service_role;

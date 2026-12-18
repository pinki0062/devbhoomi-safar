-- Single-use atomic NaCaller verification consumption and voice attempt limiting.
-- These functions are callable only by the trusted Edge Function service role.

CREATE OR REPLACE FUNCTION public.nacaller_record_voice_attempt(p_request_id text)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
  v_row public.nacaller_verifications%rowtype;
  v_attempts integer;
BEGIN
  SELECT * INTO v_row
    FROM public.nacaller_verifications
   WHERE request_id = p_request_id
   FOR UPDATE;

  IF NOT FOUND
     OR v_row.method <> 'voice'
     OR v_row.used_at IS NOT NULL
     OR v_row.expires_at <= now()
     OR v_row.status = 'expired'
  THEN
    RETURN -2;
  END IF;

  IF v_row.attempts >= 5 THEN
    RETURN -1;
  END IF;

  UPDATE public.nacaller_verifications
     SET attempts = attempts + 1
   WHERE request_id = p_request_id
   RETURNING attempts INTO v_attempts;

  RETURN v_attempts;
END;
$$;

REVOKE ALL ON FUNCTION public.nacaller_record_voice_attempt(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.nacaller_record_voice_attempt(text) TO service_role;

CREATE OR REPLACE FUNCTION public.nacaller_consume_verification(
  p_request_id text,
  p_phone text,
  p_allow_pending_missed_call boolean DEFAULT false
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
  v_row public.nacaller_verifications%rowtype;
BEGIN
  SELECT * INTO v_row
    FROM public.nacaller_verifications
   WHERE request_id = p_request_id
   FOR UPDATE;

  IF NOT FOUND
     OR v_row.phone <> p_phone
     OR v_row.used_at IS NOT NULL
     OR v_row.expires_at <= now()
     OR v_row.status = 'expired'
  THEN
    RETURN false;
  END IF;

  IF v_row.method = 'voice' AND v_row.status <> 'verified' THEN
    RETURN false;
  END IF;

  IF v_row.method = 'missed_call'
     AND v_row.status <> 'verified'
     AND NOT p_allow_pending_missed_call
  THEN
    RETURN false;
  END IF;

  UPDATE public.nacaller_verifications
     SET used_at = now(), status = 'verified'
   WHERE request_id = p_request_id AND used_at IS NULL;

  RETURN FOUND;
END;
$$;

REVOKE ALL ON FUNCTION public.nacaller_consume_verification(text, text, boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.nacaller_consume_verification(text, text, boolean) TO service_role;
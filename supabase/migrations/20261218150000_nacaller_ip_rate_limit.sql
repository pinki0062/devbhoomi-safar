-- Additional pre-authentication abuse control. Store only a one-way IP hash.
CREATE TABLE IF NOT EXISTS public.nacaller_start_ip_limits (
  ip_hash text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS nacaller_start_ip_limits_hash_created_idx
  ON public.nacaller_start_ip_limits (ip_hash, created_at DESC);
CREATE INDEX IF NOT EXISTS nacaller_start_ip_limits_created_idx
  ON public.nacaller_start_ip_limits (created_at);

ALTER TABLE public.nacaller_start_ip_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.nacaller_start_ip_limits FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.nacaller_start_ip_limits TO service_role;

CREATE OR REPLACE FUNCTION public.nacaller_allow_start_v2(
  p_phone text,
  p_ip_hash text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_phone_count integer;
  v_ip_count integer;
BEGIN
  IF p_phone !~ '^[6-9][0-9]{9}$' THEN
    RETURN false;
  END IF;
  IF p_ip_hash IS NOT NULL AND p_ip_hash !~ '^[a-f0-9]{64}$' THEN
    RETURN false;
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('phone:' || p_phone, 0));
  SELECT count(*) INTO v_phone_count
  FROM public.nacaller_start_limits
  WHERE phone = p_phone AND created_at > now() - interval '15 minutes';
  IF v_phone_count >= 3 THEN
    RETURN false;
  END IF;

  IF p_ip_hash IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended('ip:' || p_ip_hash, 0));
    SELECT count(*) INTO v_ip_count
    FROM public.nacaller_start_ip_limits
    WHERE ip_hash = p_ip_hash AND created_at > now() - interval '15 minutes';
    IF v_ip_count >= 10 THEN
      RETURN false;
    END IF;
    INSERT INTO public.nacaller_start_ip_limits(ip_hash) VALUES (p_ip_hash);
  END IF;

  INSERT INTO public.nacaller_start_limits(phone) VALUES (p_phone);

  -- Bounded retention for both small rate-limit ledgers.
  DELETE FROM public.nacaller_start_limits WHERE created_at < now() - interval '1 day';
  DELETE FROM public.nacaller_start_ip_limits WHERE created_at < now() - interval '1 day';
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.nacaller_allow_start_v2(text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.nacaller_allow_start_v2(text, text)
  TO service_role;

COMMENT ON FUNCTION public.nacaller_allow_start_v2(text, text) IS
  'Server-only NaCaller pre-auth rate limit: 3 starts per phone and 10 per trusted IP hash in 15 minutes; stores no raw IP.';

-- Atomic, single-use NaCaller challenge consumption.
-- Only the Edge Function's service role may invoke this function.
create or replace function public.nacaller_consume_verification(
  p_request_id text,
  p_phone text,
  p_allow_pending_missed_call boolean default false
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_row public.nacaller_verifications%rowtype;
begin
  select *
    into v_row
    from public.nacaller_verifications
   where request_id = p_request_id
   for update;

  if not found
     or v_row.phone <> p_phone
     or v_row.used_at is not null
     or v_row.expires_at <= now()
     or v_row.status = 'expired'
  then
    return false;
  end if;

  if v_row.method <> 'missed_call' then
    return false;
  end if;

  if v_row.status <> 'verified' and not p_allow_pending_missed_call then
    return false;
  end if;

  update public.nacaller_verifications
     set used_at = now(),
         status = 'verified'
   where request_id = p_request_id
     and used_at is null;

  return found;
end;
$$;

revoke all on function public.nacaller_consume_verification(text, text, boolean) from public, anon, authenticated;
grant execute on function public.nacaller_consume_verification(text, text, boolean) to service_role;


-- Per-challenge request budgets limit provider polling and repeated consume attempts.
CREATE TABLE IF NOT EXISTS public.nacaller_request_action_limits (
  request_id text NOT NULL,
  action text NOT NULL CHECK (action IN ('status', 'consume')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS nacaller_request_action_limits_lookup_idx
  ON public.nacaller_request_action_limits (request_id, action, created_at DESC);
ALTER TABLE public.nacaller_request_action_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.nacaller_request_action_limits FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.nacaller_request_action_limits TO service_role;

CREATE OR REPLACE FUNCTION public.nacaller_allow_request_action(
  p_request_id text,
  p_action text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_count integer;
  v_limit integer;
  v_window interval;
BEGIN
  IF p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_-]{1,200}$' THEN
    RETURN false;
  END IF;
  IF p_action = 'status' THEN
    v_limit := 12;
    v_window := interval '5 minutes';
  ELSIF p_action = 'consume' THEN
    v_limit := 5;
    v_window := interval '15 minutes';
  ELSE
    RETURN false;
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended(p_action || ':' || p_request_id, 0));
  SELECT count(*) INTO v_count
    FROM public.nacaller_request_action_limits
   WHERE request_id = p_request_id
     AND action = p_action
     AND created_at > now() - v_window;
  IF v_count >= v_limit THEN
    RETURN false;
  END IF;

  INSERT INTO public.nacaller_request_action_limits(request_id, action)
  VALUES (p_request_id, p_action);
  DELETE FROM public.nacaller_request_action_limits
   WHERE created_at < now() - interval '1 day';
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.nacaller_allow_request_action(text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.nacaller_allow_request_action(text, text)
  TO service_role;
COMMENT ON FUNCTION public.nacaller_allow_request_action(text, text) IS
  'Service-role-only per-challenge NaCaller request budget: 12 status checks per 5 minutes and 5 consume attempts per 15 minutes.';

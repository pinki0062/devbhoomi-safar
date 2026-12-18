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

  if v_row.method = 'voice' and v_row.status <> 'verified' then
    return false;
  end if;

  if v_row.method = 'missed_call'
     and v_row.status <> 'verified'
     and not p_allow_pending_missed_call
  then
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

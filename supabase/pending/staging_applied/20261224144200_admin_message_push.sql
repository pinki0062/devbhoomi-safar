-- Staging candidate: normal Admin message push queue only. No schedules, provider calls or SOS changes.
create table if not exists private.admin_message_push_queue (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  device_id uuid not null,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  session_id uuid not null,
  token_hash text not null,
  status text not null default 'queued' check (status in
    ('queued','retry','sending','ticketed','checking','provider_accepted','failed','skipped','unknown')),
  send_attempts integer not null default 0 check (send_attempts between 0 and 3),
  last_send_attempt_at timestamptz,
  lease_id uuid,
  lease_until timestamptz,
  expo_ticket_id text,
  error_code text,
  next_attempt_at timestamptz not null default now(),
  send_expires_at timestamptz not null,
  receipt_expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(notification_id, device_id)
);
alter table private.admin_message_push_queue enable row level security;
revoke all on private.admin_message_push_queue from public, anon, authenticated, service_role;
create index if not exists admin_message_push_queue_due_idx
  on private.admin_message_push_queue(status,next_attempt_at);
create index if not exists admin_message_push_queue_recipient_idx
  on private.admin_message_push_queue(recipient_id);
create index if not exists admin_message_push_queue_device_attempt_idx
  on private.admin_message_push_queue(device_id,last_send_attempt_at desc);


-- Snapshot each message's currently registered devices at insertion, not from
-- mutable inbox content. Generic payload only; no private message text in ledger.
create or replace function private.enqueue_admin_message_push()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.entity_type not in ('admin_customer_message','admin_partner_message') or new.entity_type is null then return new; end if;
  if auth.uid() is null or not private.admin_has_permission('partner_messaging')
    or new.metadata->>'sender_id' is distinct from auth.uid()::text then return new; end if;
  if new.entity_type='admin_customer_message' and not exists (
    select 1 from public.admin_accounts a where a.user_id=auth.uid() and a.active and lower(a.admin_level)='owner'
  ) then return new; end if;
  insert into private.admin_message_push_queue(notification_id,device_id,recipient_id,session_id,token_hash,send_expires_at)
  select new.id,d.id,d.user_id,d.push_session_id,
    encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex'),now()+interval '1 day'
  from public.device_push_tokens d
  join auth.sessions s on s.id=d.push_session_id and s.user_id=d.user_id
  join public.profiles p on p.id=d.user_id and p.account_status='active'
  where d.user_id=new.user_id and d.last_seen_at>now()-interval '90 days'
    and (s.not_after is null or s.not_after>now())
    and exists (select 1 from auth.refresh_tokens rt where rt.session_id=s.id and not rt.revoked)
    and not exists (select 1 from public.admin_accounts a where a.user_id=d.user_id)
    and d.expo_push_token ~ '^(ExpoPushToken|ExponentPushToken)\[[A-Za-z0-9_-]+\]$'
  on conflict (notification_id,device_id) do nothing;
  return new;
end $$;
revoke all on function private.enqueue_admin_message_push() from public,anon,authenticated,service_role;
create trigger enqueue_admin_message_push after insert on public.notifications
for each row execute function private.enqueue_admin_message_push();

create or replace function private.claim_admin_message_push_jobs(p_limit integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_result jsonb;
begin
  -- Short transaction lock serializes claims across workers (not network requests).
  perform pg_advisory_xact_lock(hashtextextended('dsafar_admin_message_push_claim_v1',0));
  -- Preserve only lightweight delivery metadata. Remove old terminal bookkeeping.
  delete from private.admin_message_push_queue
    where status in ('provider_accepted','failed','skipped','unknown')
      and updated_at < now() - interval '30 days';

  update private.admin_message_push_queue
     set status = 'unknown', error_code = 'send_lease_expired',
         lease_id = null, lease_until = null, updated_at = now()
   where status = 'sending' and lease_until <= now();
  update private.admin_message_push_queue
     set status = 'ticketed', lease_id = null, lease_until = null,
         next_attempt_at = now(), updated_at = now()
   where status = 'checking' and lease_until <= now();
  update private.admin_message_push_queue
     set status = 'skipped', error_code = 'message_expired', updated_at = now()
   where status in ('queued','retry') and send_expires_at <= now();
  update private.admin_message_push_queue
     set status = 'unknown', error_code = 'receipt_expired', updated_at = now()
   where status = 'ticketed' and receipt_expires_at <= now();

  -- Only one concurrent outbound wake-up per device; different messages are
  -- spaced by at least a minute. The durable message inbox still contains every incident.
  with candidates as (
    select distinct on (q.device_id) q.id, q.status, q.next_attempt_at
    from private.admin_message_push_queue q
    where q.next_attempt_at <= now()
      and ((q.status in ('queued','retry') and q.send_expires_at > now() and q.send_attempts < 3
            and not exists (
              select 1 from private.admin_message_push_queue recent
              where recent.device_id=q.device_id and recent.id<>q.id
                and (recent.status='sending' or recent.last_send_attempt_at>now()-interval '1 minute')
            ))
           or (q.status='ticketed' and q.receipt_expires_at>now()))
    order by q.device_id, case when q.status='ticketed' then 1 else 0 end, q.next_attempt_at, q.id
  ), due as (
    select q.id from private.admin_message_push_queue q
    join candidates c on c.id=q.id
    where q.status=c.status
    order by case when q.status='ticketed' then 1 else 0 end, q.next_attempt_at, q.id
    limit greatest(1,least(coalesce(p_limit,10),20))
    for update of q skip locked
  ), claimed as (
    update private.admin_message_push_queue q
      set status = case when q.status = 'ticketed' then 'checking' else 'sending' end,
          send_attempts = q.send_attempts + case when q.status = 'ticketed' then 0 else 1 end,
          last_send_attempt_at = case when q.status='ticketed' then q.last_send_attempt_at else now() end,
          lease_id = gen_random_uuid(), lease_until = now()+interval '2 minutes', updated_at = now()
      from due where q.id = due.id
      returning q.id, q.lease_id, q.status, q.expo_ticket_id, q.send_attempts
  )
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'lease_id',lease_id,
     'kind',case when status='checking' then 'receipt' else 'send' end,
     'ticket_id',expo_ticket_id,'attempt',send_attempts)), '[]'::jsonb)
    into v_result from claimed;
  return v_result;
end;
$$;
revoke all on function private.claim_admin_message_push_jobs(integer) from public, anon, authenticated;

create or replace function private.authorize_admin_message_push_send(p_id uuid,p_lease uuid)
returns text language sql stable security definer set search_path = '' as $$
  select d.expo_push_token
  from private.admin_message_push_queue q
  join public.notifications n on n.id=q.notification_id and n.user_id=q.recipient_id
  join public.profiles p on p.id=q.recipient_id and p.account_status='active'
  join public.device_push_tokens d on d.id=q.device_id and d.user_id=q.recipient_id
    and d.push_session_id=q.session_id
    and encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex')=q.token_hash
  join auth.sessions s on s.id=d.push_session_id and s.user_id=d.user_id
  where q.id=p_id and q.lease_id=p_lease and q.status='sending'
    and q.lease_until > now() and q.send_expires_at > now()
    and d.last_seen_at > now()-interval '90 days'
    and (s.not_after is null or s.not_after>now())
    and exists (select 1 from auth.refresh_tokens rt where rt.session_id=s.id and rt.revoked=false)
    and not exists (select 1 from public.admin_accounts a where a.user_id=d.user_id);
$$;
revoke all on function private.authorize_admin_message_push_send(uuid,uuid) from public, anon, authenticated;

create or replace function private.finish_admin_message_push_job(
  p_id uuid,p_lease uuid,p_outcome text,p_ticket text,p_code text
)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  v_q private.admin_message_push_queue%rowtype;
  v_status text;
  v_due timestamptz := now();
  v_receipt_until timestamptz;
  v_ticket text;
begin
  select * into v_q from private.admin_message_push_queue
    where id=p_id and lease_id=p_lease and lease_until>now()
      and status in ('sending','checking') for update;
  if not found then return false; end if;
  if p_code is not null and p_code not in (
    'rate_limited','device_unregistered','provider_rejected','provider_auth','provider_unknown',
    'transport_ambiguous','malformed_response','not_authorized','receipt_pending','receipt_unavailable',
    'invalid_token','send_limit','receipt_expired','preflight_unavailable') then
    raise exception 'Invalid delivery result code' using errcode='22023';
  end if;
  v_ticket := v_q.expo_ticket_id;
  v_receipt_until := v_q.receipt_expires_at;
  if v_q.status='sending' then
    if p_outcome='ticketed' and p_ticket is not null and length(p_ticket) between 1 and 200 then
      v_status := 'ticketed'; v_ticket := p_ticket;
      v_due := now()+interval '15 minutes'; v_receipt_until := now()+interval '24 hours';
    elsif p_outcome='retry' and p_code in ('rate_limited','preflight_unavailable') then
      v_due := now()+make_interval(secs=>30*v_q.send_attempts);
      v_status := case when v_q.send_attempts<3 and v_due<v_q.send_expires_at
                       then 'retry' else 'failed' end;
    elsif p_outcome in ('failed','skipped','unknown') then
      v_status := p_outcome;
    else raise exception 'Invalid send transition' using errcode='22023';
    end if;
  else
    if p_outcome='ticketed' and p_code in ('receipt_pending','receipt_unavailable','rate_limited') then
      v_due := now()+interval '5 minutes';
      v_status := case when v_due<v_q.receipt_expires_at then 'ticketed' else 'unknown' end;
    elsif p_outcome in ('provider_accepted','failed','unknown') then
      v_status := p_outcome;
    else raise exception 'Invalid receipt transition' using errcode='22023';
    end if;
  end if;
  update private.admin_message_push_queue
    set status=v_status,expo_ticket_id=v_ticket,error_code=p_code,next_attempt_at=v_due,
        receipt_expires_at=v_receipt_until,lease_id=null,lease_until=null,updated_at=now()
    where id=v_q.id;
  -- DeviceNotRegistered may concern an old token. Never delete a renewed/rebound row.
  if p_code='device_unregistered' and v_status='failed' then
    delete from public.device_push_tokens d
    where d.id=v_q.device_id and d.user_id=v_q.recipient_id and d.push_session_id=v_q.session_id
      and encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex')=v_q.token_hash;
  end if;
  return true;
end;
$$;
revoke all on function private.finish_admin_message_push_job(uuid,uuid,text,text,text) from public,anon,authenticated;

-- Public Data API wrappers are INVOKER and executable only by the server role.
-- Privileged implementations remain in the non-exposed private schema.
grant usage on schema private to service_role;
grant execute on function private.claim_admin_message_push_jobs(integer) to service_role;
grant execute on function private.authorize_admin_message_push_send(uuid,uuid) to service_role;
grant execute on function private.finish_admin_message_push_job(uuid,uuid,text,text,text) to service_role;
create or replace function public.dsafar_admin_message_push_claim(p_limit integer default 10)
returns jsonb language sql security invoker set search_path='' as $$
  select private.claim_admin_message_push_jobs(p_limit);
$$;
create or replace function public.dsafar_admin_message_push_authorize(p_id uuid,p_lease uuid)
returns text language sql security invoker set search_path='' as $$
  select private.authorize_admin_message_push_send(p_id,p_lease);
$$;
create or replace function public.dsafar_admin_message_push_finish(p_id uuid,p_lease uuid,p_outcome text,p_ticket text default null,p_code text default null)
returns boolean language sql security invoker set search_path='' as $$
  select private.finish_admin_message_push_job(p_id,p_lease,p_outcome,p_ticket,p_code);
$$;
revoke all on function public.dsafar_admin_message_push_claim(integer) from public,anon,authenticated;
revoke all on function public.dsafar_admin_message_push_authorize(uuid,uuid) from public,anon,authenticated;
revoke all on function public.dsafar_admin_message_push_finish(uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.dsafar_admin_message_push_claim(integer) to service_role;
grant execute on function public.dsafar_admin_message_push_authorize(uuid,uuid) to service_role;
grant execute on function public.dsafar_admin_message_push_finish(uuid,uuid,text,text,text) to service_role;


-- Staging-only precondition: no active delivery or real SOS/token data.
do $$
begin
  if exists(select 1 from public.sos_incidents)
     or exists(select 1 from public.device_push_tokens)
     or exists(select 1 from private.sos_push_delivery_queue)
     or exists(select 1 from cron.job)
     or to_regclass('private.sos_alarm_device_readiness') is not null
     or md5(pg_get_functiondef('private.claim_sos_push_jobs(integer)'::regprocedure)) <> '49005dffd1bf87fc847a4d26e66f8269'
     or md5(pg_get_functiondef('private.authorize_sos_push_send(uuid,uuid)'::regprocedure)) <> '341fbacb6c10e75b33497fa3cc3e3997'
  then raise exception 'Staging precondition changed; refusing migration'; end if;
end $$;
-- REVIEW DRAFT ONLY. Requires the existing staging SOS push delivery migration.
-- Do not run on staging/live. Stop all workers before a future authorized migration.
-- No actual provider call, schedule or readiness enrollment is enabled here.
do $$
begin
  if exists(select 1 from private.sos_push_delivery_queue where status in ('sending','checking')) then
    raise exception 'Stop worker and drain leases before changing SOS queue';
  end if;
end $$;
alter table private.sos_push_delivery_queue
  add column alarm_wave smallint not null default 0 check (alarm_wave between 0 and 5);
alter table private.sos_push_delivery_queue
  drop constraint sos_push_delivery_queue_incident_id_device_id_key,
  add constraint sos_push_queue_incident_device_wave_key unique(incident_id,device_id,alarm_wave);

-- Hardware readiness is distinct from token registration. Private, fail-closed:
-- only the trusted deployment operator can enroll a real tested Android device.
-- Never seed this on staging/production with synthetic or inferred readiness.
-- Future enrollment must separately verify the dedicated sound and background push.
create table private.sos_alarm_device_readiness (
  device_id uuid primary key references public.device_push_tokens(id) on delete cascade,
  session_id uuid not null references auth.sessions(id) on delete cascade,
  token_hash text not null check (token_hash ~ '^[0-9a-f]{64}$'),
  channel_version text not null check (channel_version='dsafar-sos-emergency-v1'),
  confirmed_at timestamptz not null default now()
);
alter table private.sos_alarm_device_readiness enable row level security;
revoke all on private.sos_alarm_device_readiness from public,anon,authenticated,service_role;

-- A tested device must still have the very same token/session/channel.
-- Expire readiness after seven days; normal token refresh alone cannot renew it.
create or replace function private.sos_alarm_device_ready(
  p_device uuid,p_session uuid,p_hash text
) returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from private.sos_alarm_device_readiness r
   where r.device_id=p_device and r.session_id=p_session and r.token_hash=p_hash
     and r.channel_version='dsafar-sos-emergency-v1'
     and r.confirmed_at<=now() and r.confirmed_at>now()-interval '7 days');
$$;
revoke all on function private.sos_alarm_device_ready(uuid,uuid,text) from public,anon,authenticated,service_role;

-- Intentional distinct alarm waves (not a retry of an ambiguous transport).
-- 0/1/3/5/10/15 minutes, expire at 20 minutes. Only the CURRENT wave
-- may be sent; no historical catch-up burst. Open SOS itself NEVER expires.
create or replace function private.sos_alarm_wave(p_created_at timestamptz)
returns smallint language sql stable security definer set search_path='' as $$
  select (case
    when p_created_at>now() then null
    when p_created_at>now()-interval '1 minute' then 0
    when p_created_at>now()-interval '3 minutes' then 1
    when p_created_at>now()-interval '5 minutes' then 2
    when p_created_at>now()-interval '10 minutes' then 3
    when p_created_at>now()-interval '15 minutes' then 4
    when p_created_at>now()-interval '20 minutes' then 5
    else null end)::smallint;
$$;
revoke all on function private.sos_alarm_wave(timestamptz) from public,anon,authenticated,service_role;

-- Existing untransmitted legacy jobs are deliberately stopped; receipt records remain.
update private.sos_push_delivery_queue
   set status='skipped',error_code='not_authorized',updated_at=now()
 where status in ('queued','retry');

create or replace function private.claim_sos_push_jobs(p_limit integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_result jsonb;
begin
  -- Short transaction lock serializes claims across workers (not network requests).
  perform pg_advisory_xact_lock(hashtextextended('dsafar_sos_push_claim_v1',0));
  -- Preserve only lightweight delivery metadata. Remove old terminal bookkeeping.
  delete from private.sos_push_delivery_queue
    where status in ('provider_accepted','failed','skipped','unknown')
      and updated_at < now() - interval '30 days';

  update private.sos_push_delivery_queue
     set status = 'unknown', error_code = 'send_lease_expired',
         lease_id = null, lease_until = null, updated_at = now()
   where status = 'sending' and lease_until <= now();
  update private.sos_push_delivery_queue
     set status = 'ticketed', lease_id = null, lease_until = null,
         next_attempt_at = now(), updated_at = now()
   where status = 'checking' and lease_until <= now();
  update private.sos_push_delivery_queue
     set status = 'skipped', error_code = 'alert_expired', updated_at = now()
   where status in ('queued','retry') and send_expires_at <= now();
  -- Stop pending jobs once acknowledged/resolved or the incident leaves its wave.
  update private.sos_push_delivery_queue q
     set status='skipped',error_code='not_authorized',updated_at=now()
   from public.sos_incidents si
   where si.id=q.incident_id and q.status in ('queued','retry')
     and (si.status is distinct from 'open'
          or private.sos_alarm_wave(si.created_at) is distinct from q.alarm_wave);
  update private.sos_push_delivery_queue
     set status = 'unknown', error_code = 'receipt_expired', updated_at = now()
   where status = 'ticketed' and receipt_expires_at <= now();

  -- Derive exclusively from durable SOS incidents and CURRENT Admin privileges.
  -- notifications is deliberately not the source: users can update their inbox rows.
  insert into private.sos_push_delivery_queue
    (incident_id,device_id,recipient_id,session_id,token_hash,send_expires_at,alarm_wave)
  select si.id,d.id,d.user_id,d.push_session_id,
         encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex'),
         si.created_at + (array[60,180,300,600,900,1200])[private.sos_alarm_wave(si.created_at)+1] * interval '1 second',
         private.sos_alarm_wave(si.created_at)
    from public.sos_incidents si
    cross join public.device_push_tokens d
    join auth.sessions s on s.id = d.push_session_id and s.user_id = d.user_id
   where si.status = 'open'
     and si.source in ('customer_sos','driver_sos')
     and private.sos_alarm_wave(si.created_at) is not null
     and d.platform='android'
     and private.sos_alarm_device_ready(d.id,d.push_session_id,
         encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex'))
     and d.last_seen_at > now() - interval '7 days'
     and (s.not_after is null or s.not_after > now())
     and exists (select 1 from auth.refresh_tokens rt where rt.session_id = s.id and rt.revoked = false)
     and private.sos_push_admin_allowed(d.user_id)
     and d.expo_push_token ~ '^(ExpoPushToken|ExponentPushToken)\[[A-Za-z0-9_-]+\]$'
     and not exists (select 1 from private.sos_push_delivery_queue q
                     where q.incident_id=si.id and q.device_id=d.id
                       and q.alarm_wave=private.sos_alarm_wave(si.created_at))
   order by case when private.sos_alarm_wave(si.created_at)>=2 and exists (
        select 1 from public.admin_accounts a where a.user_id=d.user_id
          and a.active=true and lower(a.admin_level)='owner') then 0 else 1 end,
      si.created_at,d.id
   limit 200
   on conflict (incident_id,device_id,alarm_wave) do nothing;

  update private.sos_push_delivery_queue q
     set status='skipped',error_code='not_authorized',updated_at=now()
   where q.status in ('queued','retry') and not exists (
     select 1 from public.device_push_tokens d
     join auth.sessions s on s.id=d.push_session_id and s.user_id=d.user_id
     where d.id=q.device_id and d.user_id=q.recipient_id and d.push_session_id=q.session_id
       and d.platform='android' and d.last_seen_at>now()-interval '7 days'
       and encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex')=q.token_hash
       and private.sos_alarm_device_ready(d.id,q.session_id,q.token_hash)
       and (s.not_after is null or s.not_after>now())
       and exists(select 1 from auth.refresh_tokens rt where rt.session_id=s.id and rt.revoked=false)
       and private.sos_push_admin_allowed(d.user_id)
   );

  -- Only one concurrent outbound wake-up per device; different incidents are
  -- spaced by at least a minute. The durable SOS inbox still contains every incident.
  with candidates as (
    select distinct on (q.device_id) q.id, q.status, q.next_attempt_at
    from private.sos_push_delivery_queue q
    where q.next_attempt_at <= now()
      and ((q.status in ('queued','retry') and q.send_expires_at > now() and q.send_attempts < 3
            and not exists (
              select 1 from private.sos_push_delivery_queue recent
              where recent.device_id=q.device_id and recent.id<>q.id
                and (recent.status='sending' or recent.last_send_attempt_at>now()-interval '1 minute')
            ))
           or (q.status='ticketed' and q.receipt_expires_at>now()))
    order by q.device_id, case when q.status='ticketed' then 1 else 0 end, q.next_attempt_at, q.id
  ), due as (
    select q.id from private.sos_push_delivery_queue q
    join candidates c on c.id=q.id
    where q.status=c.status
    order by case when q.status='ticketed' then 2
                  when q.alarm_wave>=2 and exists(
                    select 1 from public.admin_accounts a where a.user_id=q.recipient_id
                      and a.active=true and lower(a.admin_level)='owner') then 0
                  else 1 end, q.next_attempt_at, q.id
    limit greatest(1,least(coalesce(p_limit,10),20))
    for update of q skip locked
  ), claimed as (
    update private.sos_push_delivery_queue q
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
revoke all on function private.claim_sos_push_jobs(integer) from public, anon, authenticated;

create or replace function private.authorize_sos_push_send(p_id uuid,p_lease uuid)
returns text language sql stable security definer set search_path = '' as $$
  select d.expo_push_token
  from private.sos_push_delivery_queue q
  join public.sos_incidents si on si.id=q.incident_id
  join public.device_push_tokens d on d.id=q.device_id and d.user_id=q.recipient_id
    and d.push_session_id=q.session_id
    and encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex')=q.token_hash
  join auth.sessions s on s.id=d.push_session_id and s.user_id=d.user_id
  where q.id=p_id and q.lease_id=p_lease and q.status='sending'
    and q.lease_until > now() and q.send_expires_at > now()
    and si.status='open' and si.source in ('customer_sos','driver_sos')
    and private.sos_alarm_wave(si.created_at)=q.alarm_wave
    and d.platform='android'
    and private.sos_alarm_device_ready(d.id,q.session_id,q.token_hash)
    and d.last_seen_at > now()-interval '7 days'
    and (s.not_after is null or s.not_after>now())
    and exists (select 1 from auth.refresh_tokens rt where rt.session_id=s.id and rt.revoked=false)
    and private.sos_push_admin_allowed(d.user_id);
$$;
revoke all on function private.authorize_sos_push_send(uuid,uuid) from public, anon, authenticated;


-- Existing service-role wrappers and finish/receipt transition remain unchanged.

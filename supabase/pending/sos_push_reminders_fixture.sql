-- Disposable DB only. Run after sos_push_delivery_fixture.sql.
\set ON_ERROR_STOP on
do $$ begin
  if current_database()<>'dsafar_push_test' then raise exception 'Disposable test DB required'; end if;
end $$;
\ir sos_push_reminders.sql

-- Reset synthetic baseline data; restore the test Owner session removed by baseline logout test.
delete from public.sos_incidents;
insert into auth.sessions(id,user_id) values('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001');
insert into auth.refresh_tokens(session_id,revoked) values('10000000-0000-4000-8000-000000000001',false);
update public.admin_accounts set permission_set='["complaints"]' where user_id='00000000-0000-4000-8000-000000000002';
set role authenticated;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","session_id":"10000000-0000-4000-8000-000000000001"}',false);
insert into public.device_push_tokens(user_id,expo_push_token,platform)
select '00000000-0000-4000-8000-000000000001',token,platform from (values
 ('ExpoPushToken[owner_primary]','android'),('ExpoPushToken[owner_backup]','android'),
 ('ExpoPushToken[owner_untested]','android'),('ExpoPushToken[owner_stale]','android'),
 ('ExpoPushToken[owner_ios]','ios')) a(token,platform);
reset role;
select set_config('request.jwt.claims','{}',false);

do $$ begin
  if has_table_privilege('authenticated','private.sos_alarm_device_readiness','INSERT')
    or has_table_privilege('authenticated','private.sos_alarm_device_readiness','SELECT')
    or has_table_privilege('anon','private.sos_alarm_device_readiness','UPDATE')
    or has_table_privilege('service_role','private.sos_alarm_device_readiness','INSERT')
    or has_function_privilege('authenticated','private.sos_alarm_device_ready(uuid,uuid,text)','EXECUTE')
  then raise exception 'readiness grants unsafe'; end if;
end $$;

insert into public.sos_incidents(status,source,created_at) values('open','driver_sos',now());
set role service_role;
do $$ begin
  if jsonb_array_length(public.dsafar_sos_push_claim(20))<>0 then
    raise exception 'unverified legacy build received SOS';
  end if;
end $$;
reset role;

-- Fixture-only trusted operator enrollment: verify gating even when other roles
-- are given synthetic readiness, and exclude iOS, old confirmation and old token.
insert into private.sos_alarm_device_readiness(device_id,session_id,token_hash,channel_version,confirmed_at)
select d.id,d.push_session_id,encode(sha256(convert_to(d.expo_push_token,'UTF8')),'hex'),
 'dsafar-sos-emergency-v1',
 case when d.expo_push_token='ExpoPushToken[owner_stale]' then now()-interval '8 days' else now() end
from public.device_push_tokens d where d.push_session_id is not null
  and d.expo_push_token<>'ExpoPushToken[owner_untested]';

do $$
declare
  v_id uuid; v_wave integer; j jsonb; item jsonb; q record; first_q record;
  ages integer[]:=array[5,65,185,305,605,905];
  v_count integer; first_ticket uuid;
begin
  select id into v_id from public.sos_incidents;
  -- Move fixture incident clock rather than waiting 20 minutes.
  for v_wave in 0..5 loop
    update public.sos_incidents set created_at=now()-make_interval(secs=>ages[v_wave+1]) where id=v_id;
    update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes'
      where incident_id=v_id and last_send_attempt_at is not null;
    j:=public.dsafar_sos_push_claim(1);
    if jsonb_array_length(j)<>1 or j->0->>'kind'<>'send' then raise exception 'wave % first claim',v_wave; end if;
    select * into first_q from private.sos_push_delivery_queue where id=(j->0->>'id')::uuid;
    if v_wave>=2 and first_q.recipient_id<>'00000000-0000-4000-8000-000000000001' then
      raise exception 'Owner escalation priority not applied';
    end if;
    j:=j||public.dsafar_sos_push_claim(20);
    if jsonb_array_length(j)<>3 then raise exception 'wave % expected 3 tested devices, got %',v_wave,jsonb_array_length(j); end if;
    for item in select value from jsonb_array_elements(j) loop
      select * into q from private.sos_push_delivery_queue where id=(item->>'id')::uuid;
      if q.alarm_wave<>v_wave or public.dsafar_sos_push_authorize(q.id,q.lease_id) not in
       ('ExpoPushToken[owner_primary]','ExpoPushToken[owner_backup]','ExpoPushToken[device_2]')
        or public.dsafar_sos_push_authorize(q.id,q.lease_id) is null then
        raise exception 'wave recipient/authorization mismatch';
      end if;
      if v_wave=0 and first_ticket is null then
        if not public.dsafar_sos_push_finish(q.id,q.lease_id,'ticketed','fixture-wave-ticket',null) then
          raise exception 'ticket transition';
        end if;
        first_ticket:=q.id;
      else
        if not public.dsafar_sos_push_finish(q.id,q.lease_id,'unknown',null,'transport_ambiguous') then
          raise exception 'ambiguous transition';
        end if;
      end if;
    end loop;
    if jsonb_array_length(public.dsafar_sos_push_claim(20))<>0 then raise exception 'duplicate wave'; end if;
  end loop;
  select count(*) into v_count from private.sos_push_delivery_queue where incident_id=v_id;
  if v_count<>18 then raise exception 'wave ledger lost or duplicated'; end if;
  if not exists(select 1 from private.sos_push_delivery_queue where id=first_ticket and status='ticketed' and expo_ticket_id='fixture-wave-ticket') then
    raise exception 'old receipt lost';
  end if;
  update public.sos_incidents set created_at=now()-interval '21 minutes' where id=v_id;
  if jsonb_array_length(public.dsafar_sos_push_claim(20))<>0 then raise exception 'unbounded repeat'; end if;
  if not exists(select 1 from public.sos_incidents where id=v_id and status='open') then raise exception 'incident auto-closed'; end if;
  -- Receipt checks survive the end of the send window.
  update private.sos_push_delivery_queue set next_attempt_at=now() where id=first_ticket;
  j:=public.dsafar_sos_push_claim(20);
  if jsonb_array_length(j)<>1 or j->0->>'kind'<>'receipt' then raise exception 'receipt lost after wave window'; end if;
  if not public.dsafar_sos_push_finish((j->0->>'id')::uuid,(j->0->>'lease_id')::uuid,'provider_accepted',null,null) then
    raise exception 'receipt completion failed';
  end if;
  raise notice 'PASS: all 6 waves, Owner priority, 3 devices, no duplicate, bounded, receipt preserved';
end $$;

do $$
declare v_id uuid; j jsonb; q record;
begin
  update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes' where last_send_attempt_at is not null;
  -- If the monitor/worker was offline for 6 minutes, no catch-up wave burst.
  insert into public.sos_incidents(status,source,created_at) values('open','customer_sos',now()-interval '6 minutes') returning id into v_id;
  j:=public.dsafar_sos_push_claim(1);
  if jsonb_array_length(j)<>1 then raise exception 'missed-wave claim missing'; end if;
  select * into q from private.sos_push_delivery_queue where id=(j->0->>'id')::uuid;
  if q.alarm_wave<>3 or q.incident_id<>v_id then raise exception 'historical catch-up wave'; end if;
  if exists(select 1 from private.sos_push_delivery_queue where incident_id=v_id and alarm_wave<>3) then raise exception 'catch-up burst'; end if;
  -- Recheck readiness after lease, before network transport.
  update private.sos_alarm_device_readiness set token_hash=repeat('0',64) where device_id=q.device_id;
  if public.dsafar_sos_push_authorize(q.id,q.lease_id) is not null then raise exception 'changed token readiness allowed'; end if;
  update private.sos_alarm_device_readiness set token_hash=q.token_hash where device_id=q.device_id;
  -- Acknowledgment stops even a previously claimed, not-yet-sent job.
  update public.sos_incidents set status='acknowledged' where id=v_id;
  if public.dsafar_sos_push_authorize(q.id,q.lease_id) is not null then raise exception 'acknowledged SOS allowed'; end if;
  if not public.dsafar_sos_push_finish(q.id,q.lease_id,'skipped',null,'not_authorized') then raise exception 'skip transition'; end if;
  if jsonb_array_length(public.dsafar_sos_push_claim(20))<>0 then raise exception 'acknowledgment allowed follow-up'; end if;
  if exists(select 1 from private.sos_push_delivery_queue where incident_id=v_id and status in ('queued','retry')) then raise exception 'pending acknowledgment jobs not stopped'; end if;
  raise notice 'PASS: no catch-up burst, pre-send readiness recheck, acknowledge cancellation';
end $$;
select 'Isolated SOS reminder SQL assertions passed' as result;

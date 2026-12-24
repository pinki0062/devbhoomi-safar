-- Run only AFTER sos_push_delivery_fixture.sql on the same disposable database.
\set ON_ERROR_STOP on
do $$
begin
  if current_database() <> 'dsafar_push_test'
     or to_regclass('private.sos_push_delivery_queue') is null
     or not exists(select 1 from private.sos_push_delivery_queue where status='provider_accepted')
  then raise exception 'REFUSED: first run the isolated fixture in the disposable database'; end if;
end $$;

-- Private queue and worker RPC cannot be used by ordinary authenticated clients.
set role authenticated;
do $$
begin
  begin
    perform public.dsafar_sos_push_claim(10);
    raise exception 'authenticated worker claim unexpectedly allowed';
  exception when insufficient_privilege then null;
  end;
  begin
    perform count(*) from private.sos_push_delivery_queue;
    raise exception 'authenticated private queue read unexpectedly allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
set role anon;
do $$
begin
  begin
    perform public.dsafar_sos_push_claim(10);
    raise exception 'anon worker claim unexpectedly allowed';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

-- New valid Owner session, fresh device. Old incidents are resolved for this fixture.
update public.sos_incidents set status='resolved' where status='open';
insert into auth.sessions(id,user_id) values('10000000-0000-4000-8000-000000000006','00000000-0000-4000-8000-000000000001');
insert into auth.refresh_tokens(session_id,revoked) values('10000000-0000-4000-8000-000000000006',false);
set role authenticated;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","session_id":"10000000-0000-4000-8000-000000000006"}',false);
insert into public.device_push_tokens(user_id,expo_push_token,platform)
values('00000000-0000-4000-8000-000000000001','ExpoPushToken[owner_new]','android');
do $$
begin
  begin
    insert into public.device_push_tokens(user_id,expo_push_token,platform)
    values('00000000-0000-4000-8000-000000000001','invalid-token','android');
    raise exception 'invalid token accepted';
  exception when invalid_parameter_value then null;
  end;
end $$;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000003","session_id":"10000000-0000-4000-8000-000000000003"}',false);
do $$
begin
  begin
    insert into public.device_push_tokens(user_id,expo_push_token,platform)
    values ('00000000-0000-4000-8000-000000000003','ExpoPushToken[owner_new]','android')
    on conflict(expo_push_token) do update set user_id=excluded.user_id,last_seen_at=now();
    raise exception 'cross-account token takeover unexpectedly succeeded';
  exception when insufficient_privilege or unique_violation then null;
  end;
end $$;
reset role;
select set_config('request.jwt.claims','{}',false);

-- Rate-limited sends have at most 3 attempts, without creating duplicate queue rows.
insert into public.sos_incidents(status,source) values('open','driver_sos');
do $$
declare j jsonb; i integer; qid uuid;
begin
  for i in 1..3 loop
    j:=public.dsafar_sos_push_claim(10);
    if jsonb_array_length(j)<>1 or j->0->>'attempt'<>i::text then
      raise exception 'expected exactly one send attempt %: %',i,j;
    end if;
    if i=1 then qid:=(j->0->>'id')::uuid;
    elsif qid is distinct from (j->0->>'id')::uuid then raise exception 'duplicate retry row';
    end if;
    if not public.dsafar_sos_push_finish(qid,(j->0->>'lease_id')::uuid,'retry',null,'rate_limited') then
      raise exception 'retry result not recorded';
    end if;
    update private.sos_push_delivery_queue set next_attempt_at=now() where id=qid;
  end loop;
  if not exists(select 1 from private.sos_push_delivery_queue where id=qid and status='failed' and send_attempts=3) then
    raise exception 'retry cap failed';
  end if;
  if jsonb_array_length(public.dsafar_sos_push_claim(10))<>0 then raise exception 'fourth attempt'; end if;
end $$;

-- Expired send lease is unknown, not sent again.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','customer_sos');
do $$
declare j jsonb; qid uuid;
begin
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 then raise exception 'lease fixture claim failed'; end if;
  qid:=(j->0->>'id')::uuid;
  update private.sos_push_delivery_queue set lease_until=now()-interval '1 second' where id=qid;
  if jsonb_array_length(public.dsafar_sos_push_claim(10))<>0 then raise exception 'ambiguous job repeated'; end if;
  if not exists(select 1 from private.sos_push_delivery_queue where id=qid and status='unknown' and error_code='send_lease_expired') then
    raise exception 'unknown send not recorded';
  end if;
end $$;

-- Token rotated after a claim: old provider rejection cannot delete the new registration.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','driver_sos');
create temp table rotated_claim as select value job from jsonb_array_elements(public.dsafar_sos_push_claim(10));
set role authenticated;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","session_id":"10000000-0000-4000-8000-000000000006"}',false);
update public.device_push_tokens set expo_push_token='ExpoPushToken[owner_rotated]' where expo_push_token='ExpoPushToken[owner_new]';
reset role;
select set_config('request.jwt.claims','{}',false);
do $$
declare j jsonb;
begin
  if (select count(*) from rotated_claim)<>1 then raise exception 'rotation fixture claim count'; end if;
  select job into j from rotated_claim;
  if public.dsafar_sos_push_authorize((j->>'id')::uuid,(j->>'lease_id')::uuid) is not null then
    raise exception 'old token authorized after rotation';
  end if;
  if not public.dsafar_sos_push_finish((j->>'id')::uuid,(j->>'lease_id')::uuid,'failed',null,'device_unregistered') then
    raise exception 'old failure not recorded';
  end if;
  if not exists(select 1 from public.device_push_tokens where expo_push_token='ExpoPushToken[owner_rotated]') then
    raise exception 'renewed token incorrectly deleted';
  end if;
end $$;

-- Expired Auth session and revoked refresh token cannot be authorized before send.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','customer_sos');
do $$
declare j jsonb; qid uuid; lid uuid;
begin
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 then raise exception 'session fixture claim'; end if;
  qid:=(j->0->>'id')::uuid; lid:=(j->0->>'lease_id')::uuid;
  update auth.sessions set not_after=now()-interval '1 second' where id='10000000-0000-4000-8000-000000000006';
  if public.dsafar_sos_push_authorize(qid,lid) is not null then raise exception 'expired session authorized'; end if;
  update auth.sessions set not_after=null where id='10000000-0000-4000-8000-000000000006';
  update auth.refresh_tokens set revoked=true where session_id='10000000-0000-4000-8000-000000000006';
  if public.dsafar_sos_push_authorize(qid,lid) is not null then raise exception 'revoked refresh token authorized'; end if;
  update auth.refresh_tokens set revoked=false where session_id='10000000-0000-4000-8000-000000000006';
  update public.sos_incidents set status='resolved' where id=(select incident_id from private.sos_push_delivery_queue where id=qid);
  if public.dsafar_sos_push_authorize(qid,lid) is not null then raise exception 'resolved incident authorized'; end if;
  if not public.dsafar_sos_push_finish(qid,lid,'skipped',null,'not_authorized') then raise exception 'session skip failed'; end if;
end $$;

-- Ticket receipt is rechecked without retransmission, then expires as unknown.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','driver_sos');
do $$
declare j jsonb; qid uuid;
begin
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 then raise exception 'receipt fixture claim'; end if;
  qid:=(j->0->>'id')::uuid;
  if not public.dsafar_sos_push_finish(qid,(j->0->>'lease_id')::uuid,'ticketed','fixture-receipt-pending',null) then
    raise exception 'receipt ticket not recorded';
  end if;
  update private.sos_push_delivery_queue set next_attempt_at=now() where id=qid;
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 or j->0->>'kind'<>'receipt' then raise exception 'expected receipt check'; end if;
  if not public.dsafar_sos_push_finish(qid,(j->0->>'lease_id')::uuid,'ticketed',null,'receipt_pending') then
    raise exception 'receipt retry not recorded';
  end if;
  update private.sos_push_delivery_queue set receipt_expires_at=now()-interval '1 second' where id=qid;
  if jsonb_array_length(public.dsafar_sos_push_claim(10))<>0 then raise exception 'expired receipt repeated'; end if;
  if not exists(select 1 from private.sos_push_delivery_queue where id=qid and status='unknown' and error_code='receipt_expired') then
    raise exception 'receipt expiry not recorded';
  end if;
end $$;

-- Exact DeviceNotRegistered result removes only its still-matching registration.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','customer_sos');
do $$
declare j jsonb;
begin
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 then raise exception 'exact cleanup fixture claim'; end if;
  if not public.dsafar_sos_push_finish((j->0->>'id')::uuid,(j->0->>'lease_id')::uuid,'failed',null,'device_unregistered') then
    raise exception 'device cleanup outcome not recorded';
  end if;
  if exists(select 1 from public.device_push_tokens where expo_push_token='ExpoPushToken[owner_rotated]') then
    raise exception 'invalid device remained registered';
  end if;
  if not exists(select 1 from public.device_push_tokens where expo_push_token='ExpoPushToken[device_3]') then
    raise exception 'unrelated device was deleted';
  end if;
end $$;
set role authenticated;
select set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","session_id":"10000000-0000-4000-8000-000000000006"}',false);
insert into public.device_push_tokens(user_id,expo_push_token,platform)
values('00000000-0000-4000-8000-000000000001','ExpoPushToken[owner_concurrent]','android');
reset role;
select set_config('request.jwt.claims','{}',false);

-- Prepare two fresh incidents for the workflow's simultaneous independent workers.
update public.sos_incidents set status='resolved' where status='open';
update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes';
insert into public.sos_incidents(status,source) values('open','driver_sos'),('open','customer_sos');
select 'isolated SOS push regression assertions passed; concurrency fixture ready' as result;

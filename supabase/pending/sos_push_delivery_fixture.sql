-- NOT FOR STAGING/PRODUCTION. Run only in a fresh, disposable PostgreSQL cluster:
-- createdb dsafar_push_test; psql -X -v ON_ERROR_STOP=1 -d dsafar_push_test -f <this file>
-- This is a minimal isolated fixture, NOT a substitute for staged integration tests.
\set ON_ERROR_STOP on
do $$
begin
  if current_database() <> 'dsafar_push_test'
     or to_regnamespace('auth') is not null
     or to_regclass('public.device_push_tokens') is not null
     or to_regclass('public.sos_incidents') is not null then
    raise exception 'REFUSED: use an empty disposable dsafar_push_test database';
  end if;
end $$;

create role anon nologin;
create role authenticated nologin;
create role service_role nologin;
create schema auth;
create schema private;
create table auth.users(id uuid primary key);
create table auth.sessions(id uuid primary key,user_id uuid not null references auth.users(id),not_after timestamptz);
create table auth.refresh_tokens(id bigint generated always as identity primary key, session_id uuid references auth.sessions(id) on delete cascade, revoked boolean not null);
create function auth.jwt() returns jsonb language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb
$$;
create function auth.uid() returns uuid language sql stable as $$
  select nullif(auth.jwt()->>'sub','')::uuid
$$;
grant usage on schema auth to authenticated;
grant execute on function auth.jwt(), auth.uid() to authenticated;
create table public.admin_accounts(user_id uuid primary key references auth.users(id),admin_level text,active boolean,permission_set jsonb);
create table public.sos_incidents(id uuid primary key default gen_random_uuid(),status text,source text,created_at timestamptz default clock_timestamp());
\ir ../migrations/20261217_secure_device_push_tokens.sql

insert into auth.users(id) select ('00000000-0000-4000-8000-00000000000'||n)::uuid from generate_series(1,5) n;
insert into auth.sessions(id,user_id)
select ('10000000-0000-4000-8000-00000000000'||n)::uuid, ('00000000-0000-4000-8000-00000000000'||n)::uuid
from generate_series(1,5) n;
insert into auth.refresh_tokens(session_id,revoked) select id,false from auth.sessions;
insert into public.admin_accounts values
('00000000-0000-4000-8000-000000000001','Owner',true,'[]'),
('00000000-0000-4000-8000-000000000002','Operator',true,'["complaints"]'),
('00000000-0000-4000-8000-000000000003','Operator',true,'["reports"]'),
('00000000-0000-4000-8000-000000000004','Owner',false,'[]');
insert into public.device_push_tokens(user_id,expo_push_token,platform)
values ('00000000-0000-4000-8000-000000000001','ExpoPushToken[legacy_unbound]','android');

\ir sos_push_delivery.sql

-- Register all five devices as authenticated users; spoofed session/timestamps are overwritten.
set role authenticated;
do $$
declare i integer; u uuid; sess uuid;
begin
  for i in 1..5 loop
    u := ('00000000-0000-4000-8000-00000000000'||i)::uuid;
    sess := ('10000000-0000-4000-8000-00000000000'||i)::uuid;
    perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',sess)::text,false);
    insert into public.device_push_tokens(user_id,expo_push_token,platform,push_session_id,last_seen_at,created_at)
      values(u,'ExpoPushToken[device_'||i||']','android','10000000-0000-4000-8000-000000000005',now()+interval '1 year',now()-interval '1 year');
    if not exists(select 1 from public.device_push_tokens where user_id=u
        and expo_push_token='ExpoPushToken[device_'||i||']' and push_session_id=sess
        and last_seen_at<=now() and created_at>=now()-interval '1 minute') then
      raise exception 'session/timestamp binding failed';
    end if;
  end loop;
  perform set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000001","session_id":"10000000-0000-4000-8000-000000000005"}',false);
  begin
    insert into public.device_push_tokens(user_id,expo_push_token,platform)
    values('00000000-0000-4000-8000-000000000001','ExpoPushToken[forged]','android');
    raise exception 'forged session accepted';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
select set_config('request.jwt.claims','{}',false);

do $$
begin
  if has_function_privilege('anon','public.dsafar_sos_push_claim(integer)','EXECUTE')
     or has_function_privilege('authenticated','public.dsafar_sos_push_claim(integer)','EXECUTE')
     or has_function_privilege('authenticated','public.dsafar_sos_push_authorize(uuid,uuid)','EXECUTE')
     or has_function_privilege('authenticated','public.dsafar_sos_push_finish(uuid,uuid,text,text,text)','EXECUTE')
     or has_table_privilege('authenticated','private.sos_push_delivery_queue','SELECT')
     or not has_function_privilege('service_role','public.dsafar_sos_push_claim(integer)','EXECUTE') then
    raise exception 'worker grants invalid';
  end if;
end $$;

insert into public.sos_incidents(status,source) values('open','driver_sos');
insert into public.sos_incidents(status,source,created_at) values('open','customer_sos',now()-interval '10 minutes');
insert into public.sos_incidents(status,source) values('resolved','customer_sos');
set role service_role;
create temp table test_claims as select value job from jsonb_array_elements(public.dsafar_sos_push_claim(10));
reset role;

do $$
declare q record; n integer;
begin
  select count(*) into n from test_claims;
  if n<>2 then raise exception 'expected only Owner and Safety Operator, got %', n; end if;
  if jsonb_array_length(public.dsafar_sos_push_claim(10))<>0 then raise exception 'duplicate claim'; end if;
  for q in select d.*,j.job from private.sos_push_delivery_queue d
    join test_claims j on d.id=(j.job->>'id')::uuid loop
    if q.recipient_id='00000000-0000-4000-8000-000000000002' then
      update public.admin_accounts set permission_set='[]' where user_id=q.recipient_id;
      if public.dsafar_sos_push_authorize(q.id,q.lease_id) is not null then
        raise exception 'revoked permission not blocked';
      end if;
      if not public.dsafar_sos_push_finish(q.id,q.lease_id,'skipped',null,'not_authorized') then
        raise exception 'skip not recorded';
      end if;
    elsif q.recipient_id='00000000-0000-4000-8000-000000000001' then
      if public.dsafar_sos_push_authorize(q.id,q.lease_id) is distinct from 'ExpoPushToken[device_1]' then
        raise exception 'Owner authorization failed';
      end if;
      if public.dsafar_sos_push_finish(q.id,gen_random_uuid(),'failed',null,'provider_rejected') then
        raise exception 'wrong lease accepted';
      end if;
      if not public.dsafar_sos_push_finish(q.id,q.lease_id,'ticketed','fixture-ticket',null) then
        raise exception 'ticket not recorded';
      end if;
      update private.sos_push_delivery_queue set next_attempt_at=now() where id=q.id;
    else raise exception 'unexpected recipient';
    end if;
  end loop;
end $$;

do $$
declare j jsonb; q private.sos_push_delivery_queue%rowtype;
begin
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 or j->0->>'kind'<>'receipt' then raise exception 'receipt claim failed'; end if;
  if not public.dsafar_sos_push_finish((j->0->>'id')::uuid,(j->0->>'lease_id')::uuid,'provider_accepted',null,null) then
    raise exception 'receipt not recorded';
  end if;
  insert into public.sos_incidents(status,source) values('open','customer_sos');
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>0 then raise exception 'per-device push throttle failed'; end if;
  update private.sos_push_delivery_queue set last_send_attempt_at=now()-interval '2 minutes' where status='provider_accepted';
  j:=public.dsafar_sos_push_claim(10);
  if jsonb_array_length(j)<>1 then raise exception 'expected one new Owner job'; end if;
  if not public.dsafar_sos_push_finish((j->0->>'id')::uuid,(j->0->>'lease_id')::uuid,'retry',null,'rate_limited') then
    raise exception 'retry not recorded';
  end if;
  update private.sos_push_delivery_queue set next_attempt_at=now() where id=(j->0->>'id')::uuid;
  j:=public.dsafar_sos_push_claim(10);
  if j->0->>'attempt'<>'2' then raise exception 'retry attempt not incremented'; end if;
  select * into q from private.sos_push_delivery_queue where id=(j->0->>'id')::uuid;
  delete from auth.sessions where id=q.session_id;
  if public.dsafar_sos_push_authorize(q.id,q.lease_id) is not null then
    raise exception 'revoked session not blocked';
  end if;
  if exists(select 1 from public.device_push_tokens where id=q.device_id) then
    raise exception 'logout token not removed';
  end if;
  if not public.dsafar_sos_push_finish(q.id,q.lease_id,'skipped',null,'not_authorized') then
    raise exception 'revocation skip not recorded';
  end if;
  if jsonb_array_length(public.dsafar_sos_push_claim(10))<>0 then raise exception 'unexpected send'; end if;
end $$;

select 'isolated SOS push fixture assertions passed' as result;

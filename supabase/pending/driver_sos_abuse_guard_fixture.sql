-- Disposable PostgreSQL CI fixture only. Never execute on a hosted database.
\set ON_ERROR_STOP on
do $$ begin
  if current_database() <> 'dsafar_sos_guard_test'
     or to_regclass('public.sos_incidents') is not null
  then raise exception 'REFUSED: isolated fixture database required'; end if;
end $$;
create role anon nologin;
create role authenticated nologin;
create schema auth;
create schema private;
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
grant usage on schema auth to authenticated,anon;
grant execute on function auth.uid() to authenticated,anon;

-- Minimal shapes mirror the reviewed staged RPC dependencies. This is not a
-- schema restoration or a test of registration/trip-publication triggers.
create table public.profiles(id uuid primary key);
create table public.admin_accounts(user_id uuid primary key references profiles(id),admin_level text not null check(admin_level in('owner','operator')),active boolean not null,permission_set jsonb not null);
create table public.vehicles(id uuid primary key,driver_id uuid not null references profiles(id),owner_id uuid references profiles(id),registration_number text not null);
create table public.shared_taxi_trips(id uuid primary key,driver_id uuid not null references profiles(id),vehicle_id uuid not null references vehicles(id),status text not null check(status in('scheduled','started','completed','cancelled')));
create table public.shared_taxi_bookings(id uuid primary key default gen_random_uuid(),trip_id uuid references shared_taxi_trips(id),customer_id uuid references profiles(id),status text not null check(status in('pending','confirmed','cancelled')));
create table public.bookings(id uuid primary key,customer_id uuid references profiles(id));
create table public.sos_incidents(
  id uuid primary key default gen_random_uuid(),customer_id uuid references profiles(id),booking_id uuid references bookings(id),
  actor_id uuid references profiles(id),driver_id uuid references profiles(id),vehicle_id uuid references vehicles(id),owner_id uuid references profiles(id),trip_id uuid references shared_taxi_trips(id),
  source text not null default 'customer_sos',status text not null default 'open' check(status in ('open','acknowledged','resolved','false_alarm')),
  user_note text,location_latitude double precision,location_longitude double precision,location_accuracy_meters double precision,vehicle_registration_snapshot text,idempotency_key uuid,created_at timestamptz not null default now());
create unique index sos_incidents_actor_idempotency_uidx on public.sos_incidents(actor_id,idempotency_key) where idempotency_key is not null;
create index sos_incidents_driver_created_idx on public.sos_incidents(driver_id,created_at desc);
alter table public.sos_incidents enable row level security;
revoke all on public.sos_incidents from public,anon,authenticated;
create table public.notifications(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id),title text not null,body text not null,entity_type text,entity_id uuid,metadata jsonb);
create table public.audit_logs(id uuid primary key default gen_random_uuid(),actor_id uuid references profiles(id),action text not null,target_type text,target_id uuid,metadata jsonb);

-- Verified pre-change definitions. Preserve existing Customer code and RPC grants.
CREATE OR REPLACE FUNCTION public.create_driver_sos_incident(p_trip_id uuid, p_latitude double precision DEFAULT NULL::double precision, p_longitude double precision DEFAULT NULL::double precision, p_accuracy_meters double precision DEFAULT NULL::double precision, p_user_note text DEFAULT NULL::text, p_idempotency_key uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_trip public.shared_taxi_trips%rowtype;
  v_owner_id uuid;
  v_incident_id uuid;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_trip_id is null or p_idempotency_key is null then
    raise exception 'Trip and idempotency key are required' using errcode = '22023';
  end if;
  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and p_latitude not between -90 and 90)
     or (p_longitude is not null and p_longitude not between -180 and 180)
     or (p_accuracy_meters is not null and (p_accuracy_meters < 0 or p_accuracy_meters > 100000)) then
    raise exception 'Invalid SOS location data' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtext('driver_sos:' || v_actor::text), hashtext(p_idempotency_key::text));

  select t.* into v_trip
    from public.shared_taxi_trips t
   where t.id = p_trip_id and t.driver_id = v_actor
   for share;
  if not found then
    raise exception 'Trip is not assigned to the current driver' using errcode = '42501';
  end if;

  select v.owner_id into v_owner_id
    from public.vehicles v
   where v.id = v_trip.vehicle_id and v.driver_id = v_actor;

  select si.id into v_incident_id
    from public.sos_incidents si
   where si.actor_id = v_actor and si.idempotency_key = p_idempotency_key
   limit 1;
  if v_incident_id is not null then
    return v_incident_id;
  end if;

  insert into public.sos_incidents
    (customer_id, actor_id, driver_id, vehicle_id, owner_id, trip_id,
     booking_id, vehicle_registration_snapshot, source, user_note,
     location_latitude, location_longitude, location_accuracy_meters, idempotency_key)
  select null, v_actor, v_actor, v_trip.vehicle_id, v_owner_id, v_trip.id,
         null, v.registration_number, 'driver_sos',
         nullif(trim(coalesce(p_user_note,'')), ''),
         p_latitude, p_longitude, p_accuracy_meters, p_idempotency_key
    from public.vehicles v
   where v.id = v_trip.vehicle_id and v.driver_id = v_actor
  returning id into v_incident_id;

  if v_incident_id is null then
    raise exception 'Assigned vehicle record not found' using errcode = 'P0002';
  end if;

  insert into public.audit_logs (actor_id, action, target_type, target_id, metadata)
  values (v_actor, 'driver_sos_triggered', 'sos_incident', v_incident_id,
          jsonb_build_object('trip_id', v_trip.id, 'vehicle_id', v_trip.vehicle_id));

  -- Recipients are derived from trusted trip/vehicle/admin relationships, never client IDs.
  insert into public.notifications (user_id, title, body, entity_type, entity_id, metadata)
  select distinct recipients.user_id,
         'Driver SOS emergency',
         'The assigned driver has triggered an SOS alert. Please check the trip immediately.',
         'sos_incident',
         v_incident_id,
         jsonb_build_object('incident_id', v_incident_id, 'trip_id', v_trip.id,
                            'vehicle_registration', v.registration_number)
    from (
      select v_owner_id as user_id where v_owner_id is not null
      union
      select sb.customer_id
        from public.shared_taxi_bookings sb
       where sb.trip_id = v_trip.id
         and lower(sb.status) not in ('cancelled','canceled','rejected')
      union
      select aa.user_id
        from public.admin_accounts aa
       where aa.active = true
         and (lower(aa.admin_level) = 'owner'
              or (lower(aa.admin_level) = 'operator'
                  and jsonb_typeof(aa.permission_set) = 'array'
                  and aa.permission_set ? 'complaints'))
    ) recipients
    cross join public.vehicles v
   where v.id = v_trip.vehicle_id
     and recipients.user_id is not null
     and recipients.user_id <> v_actor;

  return v_incident_id;
end;
$function$;
CREATE OR REPLACE FUNCTION public.create_customer_sos_incident(p_booking_id uuid DEFAULT NULL::uuid, p_latitude double precision DEFAULT NULL::double precision, p_longitude double precision DEFAULT NULL::double precision, p_accuracy_meters double precision DEFAULT NULL::double precision, p_user_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_incident_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and p_latitude not between -90 and 90)
     or (p_longitude is not null and p_longitude not between -180 and 180)
     or (p_accuracy_meters is not null and p_accuracy_meters < 0) then
    raise exception 'Invalid SOS location data' using errcode = '22023';
  end if;
  if p_booking_id is not null and not exists (
    select 1 from public.bookings b
    where b.id = p_booking_id and b.customer_id = v_user_id
  ) then
    raise exception 'Booking does not belong to the current customer' using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(hashtext('customer_sos:' || v_user_id::text));

  select si.id into v_incident_id
  from public.sos_incidents si
  where si.customer_id = v_user_id
    and si.status in ('open','acknowledged')
    and si.created_at > now() - interval '5 minutes'
  order by si.created_at desc
  limit 1;

  if v_incident_id is not null then
    return v_incident_id;
  end if;

  insert into public.sos_incidents
    (customer_id, booking_id, user_note, location_latitude, location_longitude, location_accuracy_meters)
  values
    (v_user_id, p_booking_id, nullif(trim(coalesce(p_user_note,'')),''), p_latitude, p_longitude, p_accuracy_meters)
  returning id into v_incident_id;

  insert into public.audit_logs (actor_id, action, target_type, target_id, metadata)
  values (v_user_id, 'customer_sos_triggered', 'sos_incident', v_incident_id, jsonb_build_object('booking_id',p_booking_id));

  -- Deliver an in-app alert only to active Owner Admins and Operators with Safety permission.
  insert into public.notifications (user_id, title, body, entity_type, entity_id, metadata)
  select aa.user_id,
         'New SOS emergency incident',
         'A customer has triggered SOS. Open the Admin Safety Center to review the incident.',
         'sos_incident',
         v_incident_id,
         jsonb_build_object('incident_id',v_incident_id,'booking_id',p_booking_id)
  from public.admin_accounts aa
  where aa.active = true
    and (
      aa.admin_level = 'owner'
      or (
        aa.admin_level = 'operator'
        and jsonb_typeof(aa.permission_set) = 'array'
        and aa.permission_set ? 'complaints'
      )
    );

  return v_incident_id;
end;
$function$;
revoke all on function public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid) from public,anon;
grant execute on function public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid) to authenticated;
revoke all on function public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) from public,anon;
grant execute on function public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) to authenticated;
create temp table before_customer as select pg_get_functiondef('public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)'::regprocedure) def;
\ir driver_sos_abuse_guard.sql
do $$ begin
 if (select def from before_customer) is distinct from pg_get_functiondef('public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)'::regprocedure)
 or has_function_privilege('anon','public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid)','EXECUTE')
 or not has_function_privilege('authenticated','public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid)','EXECUTE')
 or has_table_privilege('authenticated','public.sos_incidents','INSERT') then raise exception 'Existing customer or ACL changed'; end if;
end $$;

-- all IDs/people/vehicles are fictitious and local
insert into public.profiles(id) select ('00000000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid from generate_series(1,9) n;
-- 1 driver, 2 other driver, 3 vehicle owner, 4 confirmed passenger, 5 owner admin,
-- 6 safety operator, 7 other operator, 8 cancelled passenger, 9 ordinary user
insert into public.admin_accounts values
('00000000-0000-4000-8000-000000000005','owner',true,'[]'),
('00000000-0000-4000-8000-000000000006','operator',true,'["complaints"]'),
('00000000-0000-4000-8000-000000000007','operator',true,'["fares"]');
insert into public.vehicles values
('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000003','FIXTURE-1'),
('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002',null,'FIXTURE-2');
insert into public.shared_taxi_trips values
('20000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','started'),
('20000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','scheduled'),
('20000000-0000-4000-8000-000000000003','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','completed'),
('20000000-0000-4000-8000-000000000004','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','cancelled'),
('20000000-0000-4000-8000-000000000005','00000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000002','started'),
('20000000-0000-4000-8000-000000000006','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','started'),
('20000000-0000-4000-8000-000000000007','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','started'),
('20000000-0000-4000-8000-000000000008','00000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','started');
insert into public.shared_taxi_bookings(trip_id,customer_id,status) values
('20000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000004','confirmed'),
('20000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000008','cancelled');
insert into public.bookings values('30000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000004');

set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
do $$
declare t uuid; first_id uuid; repeated_id uuid; other_id uuid; key1 uuid := '40000000-0000-4000-8000-000000000001';
begin
  for t in select unnest(array['20000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000003','20000000-0000-4000-8000-000000000004','20000000-0000-4000-8000-000000000005']::uuid[]) loop
    begin
      perform public.create_driver_sos_incident(t,p_idempotency_key=>gen_random_uuid());
      raise exception 'Ineligible trip accepted';
    exception when insufficient_privilege then null; end;
  end loop;
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000006',p_idempotency_key=>gen_random_uuid());
    raise exception 'Mismatched vehicle accepted';
  exception when sqlstate 'P0002' then null; end;
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_latitude=>95,p_longitude=>0,p_idempotency_key=>gen_random_uuid());
    raise exception 'Invalid GPS accepted';
  exception when invalid_parameter_value then null; end;
  first_id:=public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>key1);
  repeated_id:=public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>gen_random_uuid());
  if first_id is null or repeated_id is distinct from first_id then raise exception 'Rapid repeat not coalesced'; end if;
  if public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>key1) is distinct from first_id then raise exception 'Exact retry changed ID'; end if;
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000007',p_idempotency_key=>key1);
    raise exception 'Cross-trip key reuse accepted';
  exception when invalid_parameter_value then null; end;
  other_id:=public.create_driver_sos_incident('20000000-0000-4000-8000-000000000007',p_idempotency_key=>gen_random_uuid());
  if other_id is null or other_id=first_id then raise exception 'Distinct Trip emergency suppressed'; end if;
end $$;
reset role;
do $$
declare i uuid;
begin
  select id into i from public.sos_incidents where trip_id='20000000-0000-4000-8000-000000000001';
  if (select count(*) from public.sos_incidents where trip_id='20000000-0000-4000-8000-000000000001')<>1 then raise exception 'Duplicate incident'; end if;
  if (select count(*) from public.audit_logs where target_id=i and action='driver_sos_triggered')<>1 then raise exception 'Duplicate or lost audit'; end if;
  if (select count(*) from public.notifications where entity_id=i)<>4 then raise exception 'Recipient count wrong'; end if;
  if exists(select 1 from public.notifications where entity_id=i and user_id not in ('00000000-0000-4000-8000-000000000003','00000000-0000-4000-8000-000000000004','00000000-0000-4000-8000-000000000005','00000000-0000-4000-8000-000000000006')) then raise exception 'Unexpected recipient'; end if;
  if not exists(select 1 from public.sos_incidents where id=i and location_latitude is null and location_longitude is null and vehicle_registration_snapshot='FIXTURE-1') then raise exception 'GPS-free emergency or verified vehicle missing'; end if;
  update public.sos_incidents set status='resolved' where id=i;
end $$;
set role authenticated;
do $$
declare i uuid;
begin
  i:=public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>'40000000-0000-4000-8000-000000000002');
  if i is null then raise exception 'New emergency after resolution suppressed'; end if;
end $$;
reset role;
do $$ begin
  if (select count(*) from public.sos_incidents where trip_id='20000000-0000-4000-8000-000000000001')<>2 then raise exception 'Expected new emergency after closure'; end if;
  update public.sos_incidents set created_at=clock_timestamp()-interval '61 seconds' where trip_id='20000000-0000-4000-8000-000000000001' and status='open';
end $$;
set role authenticated;
select public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>gen_random_uuid());
reset role;
do $$ begin
  if (select count(*) from public.sos_incidents where trip_id='20000000-0000-4000-8000-000000000001')<>3 then raise exception 'New emergency after window suppressed'; end if;
  update public.shared_taxi_trips set status='completed' where id='20000000-0000-4000-8000-000000000001';
end $$;
set role authenticated;
do $$ begin
  if public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>'40000000-0000-4000-8000-000000000001') is null then raise exception 'Exact retry after completion failed'; end if;
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000001',p_idempotency_key=>gen_random_uuid());
    raise exception 'New SOS on completed trip accepted';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000009',false);
do $$ declare i uuid; begin
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000007',p_idempotency_key=>gen_random_uuid());
    raise exception 'Ordinary user impersonated driver';
  exception when insufficient_privilege then null; end;
  begin
    perform public.create_customer_sos_incident(p_booking_id=>'30000000-0000-4000-8000-000000000001');
    raise exception 'Foreign booking accepted';
  exception when insufficient_privilege then null; end;
  i:=public.create_customer_sos_incident();
  if i is null or public.create_customer_sos_incident() is distinct from i then raise exception 'Customer independent SOS or original duplicate handling failed'; end if;
end $$;
reset role;
set role anon;
do $$ begin
  begin
    perform public.create_driver_sos_incident('20000000-0000-4000-8000-000000000007',p_idempotency_key=>gen_random_uuid());
    raise exception 'Anonymous driver SOS allowed';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select 'PASS: driver trip/vehicle/role guards, no GPS requirement, duplicate handling, original recipients, audit, new emergency, replay, customer regression';
-- Trip 8 left untouched for the independent concurrent-worker assertion.

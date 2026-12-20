-- SOS incident records and Owner/Operator safety workflow.
-- This table is required because the existing SOS control only opened the phone dialer
-- and there was no durable incident record for the Admin Panel.
create table if not exists public.sos_incidents (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references auth.users(id) on delete cascade,
  booking_id uuid null references public.bookings(id) on delete set null,
  status text not null default 'open'
    check (status in ('open','acknowledged','resolved','false_alarm')),
  source text not null default 'customer_sos',
  user_note text null,
  admin_note text null,
  assigned_to uuid null references auth.users(id) on delete set null,
  location_latitude double precision null,
  location_longitude double precision null,
  location_accuracy_meters double precision null,
  created_at timestamptz not null default now(),
  acknowledged_at timestamptz null,
  resolved_at timestamptz null,
  constraint sos_incidents_latitude_check check (location_latitude is null or location_latitude between -90 and 90),
  constraint sos_incidents_longitude_check check (location_longitude is null or location_longitude between -180 and 180),
  constraint sos_incidents_location_pair_check check ((location_latitude is null) = (location_longitude is null))
);

create index if not exists sos_incidents_status_created_idx
  on public.sos_incidents (status, created_at desc);
create index if not exists sos_incidents_customer_created_idx
  on public.sos_incidents (customer_id, created_at desc);

alter table public.sos_incidents enable row level security;

drop policy if exists sos_incidents_customer_read_own on public.sos_incidents;
create policy sos_incidents_customer_read_own
  on public.sos_incidents for select to authenticated
  using (customer_id = auth.uid());

revoke all on public.sos_incidents from anon, authenticated;
grant select on public.sos_incidents to authenticated;

create or replace function public.create_customer_sos_incident(
  p_booking_id uuid default null,
  p_latitude double precision default null,
  p_longitude double precision default null,
  p_accuracy_meters double precision default null,
  p_user_note text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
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
$$;

create or replace function public.admin_list_sos_incidents(p_limit integer default 100)
returns table (
  incident_id uuid,
  customer_id uuid,
  customer_name text,
  customer_phone text,
  booking_id uuid,
  status text,
  source text,
  user_note text,
  admin_note text,
  assigned_to uuid,
  location_latitude double precision,
  location_longitude double precision,
  location_accuracy_meters double precision,
  created_at timestamptz,
  acknowledged_at timestamptz,
  resolved_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('complaints') then
    raise exception 'Safety management permission required' using errcode = '42501';
  end if;
  return query
    select si.id, si.customer_id, coalesce(p.full_name,'Unknown'), coalesce(p.phone,''),
           si.booking_id, si.status, si.source, si.user_note, si.admin_note, si.assigned_to,
           si.location_latitude, si.location_longitude, si.location_accuracy_meters,
           si.created_at, si.acknowledged_at, si.resolved_at
    from public.sos_incidents si
    left join public.profiles p on p.id = si.customer_id
    order by case when si.status in ('open','acknowledged') then 0 else 1 end,
             si.created_at desc
    limit greatest(1,least(coalesce(p_limit,100),300));
end;
$$;

create or replace function public.admin_update_sos_incident(
  p_incident_id uuid,
  p_status text,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_status text := lower(trim(coalesce(p_status,'')));
  v_current_status text;
begin
  if auth.uid() is null or not private.admin_has_permission('complaints') then
    raise exception 'Safety management permission required' using errcode = '42501';
  end if;
  if p_incident_id is null or v_status not in ('acknowledged','resolved','false_alarm') then
    raise exception 'Invalid SOS incident update' using errcode = '22023';
  end if;

  select si.status into v_current_status
    from public.sos_incidents si
   where si.id = p_incident_id
   for update;

  if not found then
    raise exception 'SOS incident not found' using errcode = 'P0002';
  end if;
  if not (
    (v_current_status = 'open' and v_status = 'acknowledged')
    or (v_current_status = 'acknowledged' and v_status in ('resolved','false_alarm'))
  ) then
    raise exception 'Invalid SOS status transition' using errcode = '22023';
  end if;

  update public.sos_incidents
     set status = v_status,
         admin_note = nullif(trim(coalesce(p_admin_note,'')),''),
         assigned_to = auth.uid(),
         acknowledged_at = case when v_status = 'acknowledged' then now() else acknowledged_at end,
         resolved_at = case when v_status in ('resolved','false_alarm') then now() else null end
   where id = p_incident_id;

  insert into public.audit_logs (actor_id, action, target_type, target_id, metadata)
  values (auth.uid(), 'admin_sos_incident_' || v_status, 'sos_incident', p_incident_id,
          jsonb_build_object('admin_note',nullif(trim(coalesce(p_admin_note,'')),'')));
end;
$$;

revoke all on function public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) from public, anon;
revoke all on function public.admin_list_sos_incidents(integer) from public, anon;
revoke all on function public.admin_update_sos_incident(uuid,text,text) from public, anon;
grant execute on function public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) to authenticated;
grant execute on function public.admin_list_sos_incidents(integer) to authenticated;
grant execute on function public.admin_update_sos_incident(uuid,text,text) to authenticated;


create or replace function public.admin_get_sos_incident_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_summary jsonb;
begin
  if auth.uid() is null or not private.admin_has_permission('complaints') then
    raise exception 'Safety management permission required' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'open', count(*) filter (where status = 'open'),
    'acknowledged', count(*) filter (where status = 'acknowledged'),
    'resolved', count(*) filter (where status = 'resolved'),
    'false_alarm', count(*) filter (where status = 'false_alarm'),
    'total', count(*)
  ) into v_summary
  from public.sos_incidents;
  return v_summary;
end;
$$;

revoke all on function public.admin_get_sos_incident_summary() from public, anon;
grant execute on function public.admin_get_sos_incident_summary() to authenticated;

-- Driver SOS workflow extension. Staging-first; no push delivery is claimed here.
-- Preserve the existing Customer SOS API while allowing authenticated trip drivers
-- to create a durable, idempotent incident and notify server-derived recipients.

alter table public.sos_incidents
  alter column customer_id drop not null,
  add column if not exists actor_id uuid references auth.users(id) on delete set null,
  add column if not exists driver_id uuid references auth.users(id) on delete set null,
  add column if not exists vehicle_id uuid references public.vehicles(id) on delete set null,
  add column if not exists owner_id uuid references auth.users(id) on delete set null,
  add column if not exists trip_id uuid references public.shared_taxi_trips(id) on delete set null,
  add column if not exists vehicle_registration_snapshot text,
  add column if not exists idempotency_key uuid;

update public.sos_incidents
   set actor_id = customer_id
 where actor_id is null and customer_id is not null;

create unique index if not exists sos_incidents_actor_idempotency_uidx
  on public.sos_incidents(actor_id, idempotency_key)
  where idempotency_key is not null;

create index if not exists sos_incidents_driver_created_idx
  on public.sos_incidents(driver_id, created_at desc);

drop policy if exists sos_incidents_driver_read_own on public.sos_incidents;
create policy sos_incidents_driver_read_own
  on public.sos_incidents for select to authenticated
  using (driver_id = (select auth.uid()));

create or replace function public.create_driver_sos_incident(
  p_trip_id uuid,
  p_latitude double precision default null,
  p_longitude double precision default null,
  p_accuracy_meters double precision default null,
  p_user_note text default null,
  p_idempotency_key uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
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
$$;

revoke all on function public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid) from public, anon;
grant execute on function public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid) to authenticated;

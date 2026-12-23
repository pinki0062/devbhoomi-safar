-- v375: stop exposing shared-taxi driver coordinates after a trip ends.
-- Existing rows are retained only until the trip status transition; customer RPC
-- also refuses access unless the trip is scheduled/started and the booking confirmed.

create or replace function public.clear_shared_taxi_location_after_trip_end()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
begin
  if new.status in ('completed','cancelled')
     and old.status is distinct from new.status then
    delete from public.shared_taxi_driver_locations
    where trip_id = new.id;
  end if;
  return new;
end;
$function$;

revoke all on function public.clear_shared_taxi_location_after_trip_end() from public, anon, authenticated;

drop trigger if exists trg_clear_shared_taxi_location_after_trip_end on public.shared_taxi_trips;
create trigger trg_clear_shared_taxi_location_after_trip_end
after update of status on public.shared_taxi_trips
for each row
execute function public.clear_shared_taxi_location_after_trip_end();

create or replace function public.customer_get_shared_taxi_driver_live_location(p_trip_id uuid)
returns table(
  latitude double precision,
  longitude double precision,
  accuracy_meters double precision,
  heading double precision,
  speed_mps double precision,
  updated_at timestamptz,
  is_stale boolean
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $function$
begin
  if auth.uid() is null then
    raise exception 'Login required';
  end if;

  if not exists (
    select 1
    from public.shared_taxi_trips t
    join public.shared_taxi_bookings b on b.trip_id = t.id
    where t.id = p_trip_id
      and b.customer_id = auth.uid()
      and b.status = 'confirmed'
      and t.status in ('scheduled','started')
  ) then
    raise exception 'Only confirmed passengers on an active sharing trip can view driver location';
  end if;

  return query
  select
    l.latitude,
    l.longitude,
    l.accuracy_meters,
    l.heading,
    l.speed_mps,
    l.updated_at,
    (l.updated_at < now() - interval '45 seconds' or l.expires_at < now()) as is_stale
  from public.shared_taxi_driver_locations l
  where l.trip_id = p_trip_id
    and l.expires_at > now();
end;
$function$;

revoke all on function public.customer_get_shared_taxi_driver_live_location(uuid) from public, anon;
grant execute on function public.customer_get_shared_taxi_driver_live_location(uuid) to authenticated;

-- Expired rows from abandoned/stale trips are inaccessible via the RPC already;
-- remove them periodically as storage hygiene. pg_cron is enabled in this project.
do $schedule$
declare
  v_job_id bigint;
begin
  select jobid into v_job_id
  from cron.job
  where jobname = 'devbhoomi-expired-sharing-location-cleanup';

  if v_job_id is not null then
    perform cron.unschedule(v_job_id);
  end if;

  perform cron.schedule(
    'devbhoomi-expired-sharing-location-cleanup',
    '*/5 * * * *',
    'delete from public.shared_taxi_driver_locations where expires_at <= now();'
  );
end;
$schedule$;

create table if not exists public.taxi_driver_locations (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  driver_id uuid not null references public.driver_profiles(user_id) on delete cascade,
  latitude double precision not null check(latitude between -90 and 90),
  longitude double precision not null check(longitude between -180 and 180),
  accuracy_meters double precision,
  heading double precision,
  speed_mps double precision,
  updated_at timestamptz not null default now()
);
alter table public.taxi_driver_locations enable row level security;
revoke all on public.taxi_driver_locations from anon,authenticated;

create or replace function public.driver_update_taxi_live_location(
  p_booking_id uuid,p_latitude double precision,p_longitude double precision,
  p_accuracy_meters double precision default null,p_heading double precision default null,p_speed_mps double precision default null
)
returns timestamptz language plpgsql security definer
set search_path to 'public','pg_temp'
as $function$
declare v_now timestamptz:=now();
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_booking_id is null or p_latitude is null or p_longitude is null
    or p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    raise exception 'Valid GPS coordinates are required';
  end if;
  if p_accuracy_meters is not null and (p_accuracy_meters<0 or p_accuracy_meters>10000) then raise exception 'Invalid GPS accuracy'; end if;
  if not exists(select 1 from public.bookings b where b.id=p_booking_id and b.driver_id=auth.uid() and b.status in ('driver_arriving','ongoing')) then
    raise exception 'Location sharing is allowed only for your assigned arriving/ongoing ride';
  end if;
  insert into public.taxi_driver_locations(booking_id,driver_id,latitude,longitude,accuracy_meters,heading,speed_mps,updated_at)
  values(p_booking_id,auth.uid(),p_latitude,p_longitude,p_accuracy_meters,p_heading,p_speed_mps,v_now)
  on conflict(booking_id) do update set driver_id=excluded.driver_id,latitude=excluded.latitude,longitude=excluded.longitude,
    accuracy_meters=excluded.accuracy_meters,heading=excluded.heading,speed_mps=excluded.speed_mps,updated_at=v_now;
  return v_now;
end;
$function$;

create or replace function public.customer_get_taxi_driver_location(p_booking_id uuid)
returns table(latitude double precision,longitude double precision,accuracy_meters double precision,heading double precision,speed_mps double precision,updated_at timestamptz,is_stale boolean)
language plpgsql stable security definer set search_path to 'public','pg_temp'
as $function$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.bookings b where b.id=p_booking_id and b.customer_id=auth.uid() and b.status in ('accepted','driver_arriving','ongoing')) then
    raise exception 'Active taxi booking not found';
  end if;
  return query select l.latitude,l.longitude,l.accuracy_meters,l.heading,l.speed_mps,l.updated_at,
    (l.updated_at < now()-interval '2 minutes') from public.taxi_driver_locations l where l.booking_id=p_booking_id;
end;
$function$;

create or replace function public.admin_get_taxi_driver_location(p_booking_id uuid)
returns table(latitude double precision,longitude double precision,accuracy_meters double precision,heading double precision,speed_mps double precision,updated_at timestamptz,is_stale boolean)
language plpgsql stable security definer set search_path to 'public','private','pg_temp'
as $function$
begin
  if auth.uid() is null or not private.admin_has_permission('booking_management') then raise exception 'Booking management permission required'; end if;
  return query select l.latitude,l.longitude,l.accuracy_meters,l.heading,l.speed_mps,l.updated_at,
    (l.updated_at < now()-interval '2 minutes') from public.taxi_driver_locations l where l.booking_id=p_booking_id;
end;
$function$;

revoke all on function public.driver_update_taxi_live_location(uuid,double precision,double precision,double precision,double precision,double precision) from public,anon;
grant execute on function public.driver_update_taxi_live_location(uuid,double precision,double precision,double precision,double precision,double precision) to authenticated;
revoke all on function public.customer_get_taxi_driver_location(uuid) from public,anon;
grant execute on function public.customer_get_taxi_driver_location(uuid) to authenticated;
revoke all on function public.admin_get_taxi_driver_location(uuid) from public,anon;
grant execute on function public.admin_get_taxi_driver_location(uuid) to authenticated;

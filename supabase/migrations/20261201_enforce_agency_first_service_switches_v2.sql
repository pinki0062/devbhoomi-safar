-- Agency-first service controls: database enforcement for taxi and sharing services.
-- Applied to the connected Supabase project on 2026-12-01.

create or replace function public.enforce_platform_service_before_booking()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_key text;
begin
  if new.booking_type = 'local' then v_key := 'local_taxi';
  elsif new.booking_type in ('outstation_personal','outstation') then v_key := 'outstation_taxi';
  else return new;
  end if;
  if not exists (select 1 from public.platform_service_settings s where s.service_key=v_key and s.enabled=true) then
    raise exception 'यह Taxi सेवा अभी उपलब्ध नहीं है। कृपया बाद में प्रयास करें।' using errcode='55000';
  end if;
  return new;
end; $$;

drop trigger if exists trg_platform_service_booking_guard on public.bookings;
create trigger trg_platform_service_booking_guard before insert on public.bookings
for each row execute function public.enforce_platform_service_before_booking();

create or replace function public.enforce_platform_sharing_trip_service()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from public.platform_service_settings where service_key='sharing_taxi' and enabled=true) then
    raise exception 'Sharing Taxi सेवा अभी शुरू नहीं हुई है।' using errcode='55000';
  end if;
  return new;
end; $$;

drop trigger if exists trg_platform_service_sharing_trip_guard on public.shared_taxi_trips;
create trigger trg_platform_service_sharing_trip_guard before insert on public.shared_taxi_trips
for each row execute function public.enforce_platform_sharing_trip_service();

create or replace function public.enforce_platform_sharing_booking_service()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from public.platform_service_settings where service_key='sharing_taxi' and enabled=true) then
    raise exception 'Sharing Taxi सेवा अभी शुरू नहीं हुई है।' using errcode='55000';
  end if;
  return new;
end; $$;

drop trigger if exists trg_platform_service_sharing_booking_guard on public.shared_taxi_bookings;
create trigger trg_platform_service_sharing_booking_guard before insert on public.shared_taxi_bookings
for each row execute function public.enforce_platform_sharing_booking_service();

create or replace function public.customer_list_available_sharing_trips()
returns table(id uuid,pickup text,drop_location text,departure_at timestamptz,total_seats integer,
  available_seats integer,fare_per_seat numeric,pickup_district text,pickup_locality text)
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.platform_service_settings where service_key='sharing_taxi' and enabled=true) then return; end if;
  return query
  select t.id,t.pickup,t.drop_location,t.departure_at,t.total_seats,t.available_seats,t.fare_per_seat,t.pickup_district,t.pickup_locality
  from public.shared_taxi_trips t
  join public.driver_profiles dp on dp.user_id=t.driver_id
  join public.vehicles v on v.id=t.vehicle_id and v.driver_id=t.driver_id
  join public.service_areas sa on sa.id=t.pickup_service_area_id
  where t.status='scheduled' and t.available_seats>0 and t.departure_at>=now()+interval '2 hours'
    and t.pickup_service_area_id is not null and sa.active=true
    and dp.verification_status='approved' and dp.online=true
    and t.pickup_service_area_id=any(coalesce(dp.service_areas,array[]::uuid[]))
    and (cardinality(coalesce(dp.admin_service_areas,array[]::uuid[]))=0 or t.pickup_service_area_id=any(dp.admin_service_areas))
    and v.active=true and v.verification_status='approved'
  order by t.departure_at asc;
end; $$;

revoke all on function public.enforce_platform_service_before_booking() from public,anon,authenticated;
revoke all on function public.enforce_platform_sharing_trip_service() from public,anon,authenticated;
revoke all on function public.enforce_platform_sharing_booking_service() from public,anon,authenticated;

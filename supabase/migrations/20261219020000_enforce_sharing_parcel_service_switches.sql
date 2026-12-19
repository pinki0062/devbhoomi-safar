-- Enforce Admin service switches on the database write path.
-- This closes direct-client/RPC bypasses for Sharing trips/bookings and Parcel bookings.
create or replace function private.enforce_platform_service_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_service_key text;
  v_enabled boolean;
  v_message text;
begin
  if tg_table_name in ('shared_taxi_trips','shared_taxi_bookings') then
    v_service_key := 'sharing_taxi';
  elsif tg_table_name = 'parcel_bookings' then
    v_service_key := 'parcel';
  else
    raise exception 'Unsupported service-switch target';
  end if;

  select ps.enabled, nullif(ps.customer_message,'')
    into v_enabled, v_message
  from public.platform_service_settings ps
  where ps.service_key = v_service_key;

  if coalesce(v_enabled,false) is not true then
    raise exception '%', coalesce(v_message, 'यह सेवा अभी Admin द्वारा बंद है।');
  end if;

  return new;
end;
$$;

revoke all on function private.enforce_platform_service_before_insert() from public, anon, authenticated;

drop trigger if exists enforce_sharing_service_on_trip_insert on public.shared_taxi_trips;
create trigger enforce_sharing_service_on_trip_insert
before insert on public.shared_taxi_trips
for each row execute function private.enforce_platform_service_before_insert();

drop trigger if exists enforce_sharing_service_on_booking_insert on public.shared_taxi_bookings;
create trigger enforce_sharing_service_on_booking_insert
before insert on public.shared_taxi_bookings
for each row execute function private.enforce_platform_service_before_insert();

drop trigger if exists enforce_parcel_service_on_booking_insert on public.parcel_bookings;
create trigger enforce_parcel_service_on_booking_insert
before insert on public.parcel_bookings
for each row execute function private.enforce_platform_service_before_insert();

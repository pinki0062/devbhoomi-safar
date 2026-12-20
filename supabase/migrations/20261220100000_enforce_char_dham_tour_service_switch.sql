-- Enforce the Admin Tour Packages switch for Char Dham bookings too.
-- The existing service-switch trigger function is private and not executable by clients.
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
  elsif tg_table_name = 'char_dham_bookings' then
    v_service_key := 'tour_packages';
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

drop trigger if exists enforce_char_dham_service_on_booking_insert on public.char_dham_bookings;
create trigger enforce_char_dham_service_on_booking_insert
before insert on public.char_dham_bookings
for each row execute function private.enforce_platform_service_before_insert();

-- Customer account controls and server-side protection for new bookings.
-- Source-only migration: do not apply to the live project without separate approval.

-- A normal authenticated profile is also a customer account. Partner roles are
-- additive, so a Driver/Hotel Owner can still use customer services. Admin
-- accounts are deliberately excluded from the Customer count/list.
insert into public.user_roles(user_id, role)
select p.id, 'customer'
from public.profiles p
where not exists (
  select 1 from public.admin_accounts aa where aa.user_id = p.id
)
on conflict (user_id, role) do nothing;

create or replace function public.ensure_my_customer_role()
returns boolean
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if exists (select 1 from public.admin_accounts aa where aa.user_id = auth.uid()) then
    return false;
  end if;
  insert into public.user_roles(user_id, role)
  values (auth.uid(), 'customer')
  on conflict (user_id, role) do nothing;
  return true;
end;
$$;

create or replace function public.admin_list_customer_profiles(
  p_search text default null,
  p_limit integer default 100
)
returns table (
  id uuid,
  full_name text,
  phone text,
  email text,
  account_status text,
  created_at timestamptz,
  taxi_booking_count bigint,
  sharing_booking_count bigint,
  parcel_booking_count bigint,
  hotel_booking_count bigint,
  tour_booking_count bigint,
  char_dham_booking_count bigint
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('reports') then
    raise exception 'Reports permission required' using errcode = '42501';
  end if;

  return query
  select p.id, p.full_name, p.phone, p.email, p.account_status, p.created_at,
    (select count(*) from public.bookings b where b.customer_id = p.id),
    (select count(*) from public.shared_taxi_bookings sb where sb.customer_id = p.id),
    (select count(*) from public.parcel_bookings pb where pb.customer_id = p.id),
    (select count(*) from public.hotel_booking_groups hbg where hbg.customer_id = p.id)
      + (select count(*) from public.hotel_bookings hb where hb.customer_id = p.id),
    (select count(*) from public.tour_bookings tb where tb.customer_id = p.id),
    (select count(*) from public.char_dham_bookings cdb where cdb.customer_id = p.id)
  from public.profiles p
  where exists (
    select 1 from public.user_roles ur
    where ur.user_id = p.id and ur.role = 'customer'
  )
  and (
    nullif(trim(coalesce(p_search, '')), '') is null
    or coalesce(p.full_name, '') ilike '%' || trim(p_search) || '%'
    or coalesce(p.phone, '') ilike '%' || trim(p_search) || '%'
    or p.id::text ilike '%' || trim(p_search) || '%'
  )
  order by p.created_at desc
  limit greatest(1, least(coalesce(p_limit, 100), 300));
end;
$$;

create or replace function public.admin_set_customer_account_status(
  p_user_id uuid,
  p_status text
)
returns text
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_old_status text;
begin
  if auth.uid() is null or not public.is_devboomi_owner() then
    raise exception 'Owner permission required' using errcode = '42501';
  end if;
  if p_user_id is null or p_user_id = auth.uid() then
    raise exception 'Invalid target account' using errcode = '22023';
  end if;
  if p_status is null or p_status not in ('active', 'blocked', 'suspended') then
    raise exception 'Unsupported account status' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.user_roles ur
    where ur.user_id = p_user_id and ur.role = 'customer'
  ) then
    raise exception 'Customer account not found' using errcode = 'P0002';
  end if;

  select p.account_status into v_old_status
  from public.profiles p where p.id = p_user_id for update;
  if not found then
    raise exception 'Profile not found' using errcode = 'P0002';
  end if;
  if v_old_status = p_status then
    return p_status;
  end if;

  update public.profiles
  set account_status = p_status, updated_at = now()
  where id = p_user_id;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values (
    auth.uid(),
    case p_status when 'active' then 'customer_account_reactivated'
      when 'blocked' then 'customer_account_blocked'
      else 'customer_account_suspended' end,
    'customer',
    p_user_id,
    jsonb_build_object('old_status', v_old_status, 'new_status', p_status)
  );
  return p_status;
end;
$$;

-- Prevent users from changing their own account status through the existing
-- self-profile UPDATE policy. Owner-only RPC above is the supported pathway.
create or replace function private.guard_profile_account_status_change()
returns trigger
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
begin
  if new.account_status is distinct from old.account_status
     and not public.is_devboomi_owner() then
    raise exception 'Only the Admin Owner can change account status'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_guard_account_status_change on public.profiles;
create trigger profiles_guard_account_status_change
before update of account_status on public.profiles
for each row execute function private.guard_profile_account_status_change();

-- A blocked/suspended profile cannot create new taxi, sharing, hotel or parcel
-- bookings, including when creation is performed through an existing RPC.
create or replace function private.guard_active_customer_booking()
returns trigger
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_customer_id uuid;
  v_status text;
  v_service_key text;
  v_service_enabled boolean;
  v_customer_message text;
begin
  v_customer_id := nullif(to_jsonb(new)->>'customer_id', '')::uuid;
  if v_customer_id is null then
    raise exception 'Customer account is required' using errcode = '23502';
  end if;

  select p.account_status into v_status
  from public.profiles p
  where p.id = v_customer_id;

  if v_status is distinct from 'active' then
    raise exception 'This account is not active and cannot create bookings'
      using errcode = '42501';
  end if;

  v_service_key := case tg_table_name
    when 'bookings' then case lower(trim(coalesce(to_jsonb(new)->>'booking_type','')))
      when 'local' then 'local_taxi'
      when 'outstation_personal' then 'outstation_taxi'
      when 'personal' then 'outstation_taxi'
      when 'outstation' then 'outstation_taxi'
      when 'outstation_sharing' then 'sharing_taxi'
      else null end
    when 'shared_taxi_bookings' then 'sharing_taxi'
    when 'hotel_bookings' then 'hotel'
    when 'hotel_booking_groups' then 'hotel'
    when 'parcel_bookings' then 'parcel'
    when 'tour_bookings' then 'tour_packages'
    when 'char_dham_bookings' then 'tour_packages'
    else null
  end;

  if v_service_key is null then
    raise exception 'Booking service type is not supported by the service guard'
      using errcode = '22023';
  end if;

  select ps.enabled, ps.customer_message
    into v_service_enabled, v_customer_message
  from public.platform_service_settings ps
  where ps.service_key = v_service_key;

  if not found or v_service_enabled is distinct from true then
    raise exception '%', coalesce(
      nullif(v_customer_message,''),
      'This service is currently disabled by Admin.'
    ) using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists bookings_require_active_customer on public.bookings;
create trigger bookings_require_active_customer
before insert on public.bookings
for each row execute function private.guard_active_customer_booking();

drop trigger if exists hotel_bookings_require_active_customer on public.hotel_bookings;
create trigger hotel_bookings_require_active_customer
before insert on public.hotel_bookings
for each row execute function private.guard_active_customer_booking();

drop trigger if exists parcel_bookings_require_active_customer on public.parcel_bookings;
create trigger parcel_bookings_require_active_customer
before insert on public.parcel_bookings
for each row execute function private.guard_active_customer_booking();

drop trigger if exists shared_taxi_bookings_require_active_customer on public.shared_taxi_bookings;
create trigger shared_taxi_bookings_require_active_customer
before insert on public.shared_taxi_bookings
for each row execute function private.guard_active_customer_booking();

drop trigger if exists hotel_booking_groups_require_active_customer on public.hotel_booking_groups;
create trigger hotel_booking_groups_require_active_customer
before insert on public.hotel_booking_groups
for each row execute function private.guard_active_customer_booking();

drop trigger if exists tour_bookings_require_active_customer on public.tour_bookings;
create trigger tour_bookings_require_active_customer
before insert on public.tour_bookings
for each row execute function private.guard_active_customer_booking();

drop trigger if exists char_dham_bookings_require_active_customer on public.char_dham_bookings;
create trigger char_dham_bookings_require_active_customer
before insert on public.char_dham_bookings
for each row execute function private.guard_active_customer_booking();

revoke all on function public.ensure_my_customer_role() from public, anon;
grant execute on function public.ensure_my_customer_role() to authenticated;
revoke all on function public.admin_list_customer_profiles(text, integer) from public, anon;
grant execute on function public.admin_list_customer_profiles(text, integer) to authenticated;
revoke all on function public.admin_set_customer_account_status(uuid, text) from public, anon;
grant execute on function public.admin_set_customer_account_status(uuid, text) to authenticated;
revoke all on function private.guard_profile_account_status_change() from public, anon, authenticated;
revoke all on function private.guard_active_customer_booking() from public, anon, authenticated;

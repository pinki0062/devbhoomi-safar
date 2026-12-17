-- Char Dham vehicle-based bookings. Keeps existing per-person tour packages unchanged.
create table if not exists public.char_dham_rates (
  dham_option text primary key check (dham_option in ('one_dham','two_dham','four_dham')),
  vehicle_price numeric(12,2) not null check (vehicle_price >= 0),
  duration_days integer not null check (duration_days >= 1),
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

insert into public.char_dham_rates(dham_option,vehicle_price,duration_days,active)
values ('one_dham',15000,4,true),('two_dham',25000,7,true),('four_dham',40000,10,true)
on conflict (dham_option) do nothing;

create table if not exists public.char_dham_bookings (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references auth.users(id) on delete restrict,
  dham_option text not null references public.char_dham_rates(dham_option),
  package_title text not null,
  travel_date date not null,
  passenger_count integer not null check (passenger_count between 1 and 20),
  vehicle_price numeric(12,2) not null check (vehicle_price >= 0),
  booking_status text not null default 'pending' check (booking_status in ('pending','confirmed','assigned','cancelled','completed')),
  assigned_driver_id uuid references public.driver_profiles(user_id) on delete set null,
  assigned_vehicle_id uuid references public.vehicles(id) on delete set null,
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint char_dham_driver_vehicle_pair check (
    (assigned_driver_id is null and assigned_vehicle_id is null)
    or (assigned_driver_id is not null and assigned_vehicle_id is not null)
  )
);

create index if not exists char_dham_bookings_customer_idx on public.char_dham_bookings(customer_id,created_at desc);
create index if not exists char_dham_bookings_driver_idx on public.char_dham_bookings(assigned_driver_id,travel_date);

alter table public.char_dham_rates enable row level security;
alter table public.char_dham_bookings enable row level security;
revoke all on public.char_dham_rates, public.char_dham_bookings from anon, authenticated;
grant select on public.char_dham_rates to authenticated;
grant select on public.char_dham_bookings to authenticated;

drop policy if exists char_dham_rates_read_active on public.char_dham_rates;
create policy char_dham_rates_read_active on public.char_dham_rates
for select to authenticated using (active or private.admin_has_permission('booking_management'));

drop policy if exists char_dham_bookings_read_parties on public.char_dham_bookings;
create policy char_dham_bookings_read_parties on public.char_dham_bookings
for select to authenticated using (
  customer_id=auth.uid()
  or assigned_driver_id=auth.uid()
  or private.admin_has_permission('booking_management')
);

create or replace function public.create_char_dham_booking(
  p_dham_option text, p_travel_date date, p_passenger_count integer
) returns uuid
language plpgsql security definer
set search_path = public, private, pg_temp
as $$
declare v_customer uuid := auth.uid(); v_rate public.char_dham_rates; v_id uuid; v_title text;
begin
  if v_customer is null then raise exception 'Login required'; end if;
  if p_travel_date is null or p_travel_date < current_date then raise exception 'Travel date must be today or later'; end if;
  if p_passenger_count is null or p_passenger_count < 1 or p_passenger_count > 20 then raise exception 'Passenger count must be 1 to 20'; end if;
  select * into v_rate from public.char_dham_rates where dham_option=p_dham_option and active=true for share;
  if not found then raise exception 'Selected Char Dham package is unavailable'; end if;
  v_title := case p_dham_option when 'one_dham' then '1 Dham Yatra' when 'two_dham' then '2 Dham Yatra' else '4 Dham Char Dham Yatra' end;
  insert into public.char_dham_bookings(customer_id,dham_option,package_title,travel_date,passenger_count,vehicle_price)
  values(v_customer,p_dham_option,v_title,p_travel_date,p_passenger_count,v_rate.vehicle_price)
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.admin_set_char_dham_rate(
  p_dham_option text, p_vehicle_price numeric, p_duration_days integer, p_active boolean default true
) returns public.char_dham_rates
language plpgsql security definer
set search_path = public, private, pg_temp
as $$
declare v_row public.char_dham_rates;
begin
  if not private.admin_has_permission('booking_management') then raise exception 'Permission denied: booking_management'; end if;
  if p_dham_option not in ('one_dham','two_dham','four_dham') or p_vehicle_price is null or p_vehicle_price < 0 or p_duration_days is null or p_duration_days < 1 then
    raise exception 'Invalid Char Dham rate';
  end if;
  insert into public.char_dham_rates(dham_option,vehicle_price,duration_days,active,updated_at)
  values(p_dham_option,p_vehicle_price,p_duration_days,coalesce(p_active,true),now())
  on conflict(dham_option) do update set vehicle_price=excluded.vehicle_price,duration_days=excluded.duration_days,active=excluded.active,updated_at=now()
  returning * into v_row;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'admin_set_char_dham_rate','char_dham_rate',null,jsonb_build_object('option',p_dham_option,'vehicle_price',p_vehicle_price,'duration_days',p_duration_days,'active',p_active));
  return v_row;
end;
$$;

create or replace function public.admin_assign_char_dham_driver(
  p_booking_id uuid, p_driver_id uuid, p_vehicle_id uuid
) returns public.char_dham_bookings
language plpgsql security definer
set search_path = public, private, pg_temp
as $$
declare v_row public.char_dham_bookings;
begin
  if not private.admin_has_permission('booking_management') then raise exception 'Permission denied: booking_management'; end if;
  if not exists (
    select 1 from public.driver_profiles d
    where d.user_id=p_driver_id and lower(d.verification_status)='approved'
  ) then raise exception 'Driver is not approved'; end if;
  if not exists (
    select 1 from public.vehicles v
    where v.id=p_vehicle_id and v.driver_id=p_driver_id and v.active=true and lower(v.verification_status)='approved'
  ) then raise exception 'Vehicle is not active and approved for this driver'; end if;
  update public.char_dham_bookings
  set assigned_driver_id=p_driver_id,assigned_vehicle_id=p_vehicle_id,booking_status='assigned',updated_at=now()
  where id=p_booking_id and booking_status in ('pending','confirmed','assigned')
  returning * into v_row;
  if not found then raise exception 'Char Dham booking not found or cannot be assigned'; end if;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'admin_assign_char_dham_driver','char_dham_booking',v_row.id,jsonb_build_object('driver_id',p_driver_id,'vehicle_id',p_vehicle_id));
  return v_row;
end;
$$;

revoke all on function public.create_char_dham_booking(text,date,integer) from public, anon;
revoke all on function public.admin_set_char_dham_rate(text,numeric,integer,boolean) from public, anon;
revoke all on function public.admin_assign_char_dham_driver(uuid,uuid,uuid) from public, anon;
grant execute on function public.create_char_dham_booking(text,date,integer) to authenticated;
grant execute on function public.admin_set_char_dham_rate(text,numeric,integer,boolean) to authenticated;
grant execute on function public.admin_assign_char_dham_driver(uuid,uuid,uuid) to authenticated;

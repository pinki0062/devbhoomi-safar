-- Devbhoomi Safar v322 — reviewed candidate for Admin-approved physical Sharing seats.
-- Reviewed v321 candidate. Apply after backup and validation; this source archive does not imply deployment.
-- Seat codes/positions are entered by Admin from the actual vehicle layout; none are invented.

begin;

-- The live booking RPC already creates pending requests, but the live status constraint
-- allowed only confirmed/cancelled. Align the constraint with the existing workflow.
alter table public.shared_taxi_bookings
  drop constraint if exists shared_taxi_bookings_status_check;
alter table public.shared_taxi_bookings
  add constraint shared_taxi_bookings_status_check
  check (status = any (array['pending'::text,'confirmed'::text,'cancelled'::text]));

create table if not exists public.vehicle_seat_layouts (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  seat_code text not null check (length(trim(seat_code)) between 1 and 12),
  seat_zone text not null check (seat_zone in ('front','middle','rear')),
  row_number integer not null check (row_number > 0),
  position_label text not null check (length(trim(position_label)) between 1 and 40),
  is_admin_approved boolean not null default true,
  approved_by uuid references public.profiles(id),
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (vehicle_id, seat_code)
);
comment on table public.vehicle_seat_layouts is
  'Admin-entered physical passenger seats for an approved vehicle. Driver seat is never represented.';

create table if not exists public.sharing_trip_seat_inventory (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.shared_taxi_trips(id) on delete cascade,
  seat_code text not null,
  seat_zone text not null check (seat_zone in ('front','middle','rear')),
  row_number integer not null check (row_number > 0),
  position_label text not null,
  seat_status text not null default 'available'
    check (seat_status in ('available','pending','confirmed','parcel_reserved','closed')),
  booking_id uuid references public.shared_taxi_bookings(id),
  surcharge_inr numeric(10,2) not null default 0 check (surcharge_inr >= 0),
  updated_at timestamptz not null default now(),
  unique (trip_id, seat_code),
  check (seat_status not in ('pending','confirmed') or booking_id is not null),
  check (seat_status not in ('available','parcel_reserved') or booking_id is null)
);
comment on table public.sharing_trip_seat_inventory is
  'Immutable trip-level snapshot of Admin-approved physical passenger seats and live booking status.';

create index if not exists sharing_trip_seat_inventory_trip_status_idx
  on public.sharing_trip_seat_inventory(trip_id, seat_status);
create index if not exists sharing_trip_seat_inventory_booking_idx
  on public.sharing_trip_seat_inventory(booking_id) where booking_id is not null;

alter table public.vehicle_seat_layouts enable row level security;
alter table public.sharing_trip_seat_inventory enable row level security;
revoke all on public.vehicle_seat_layouts from anon, authenticated;
revoke all on public.sharing_trip_seat_inventory from anon, authenticated;
drop policy if exists sharing_seat_inventory_customer_read on public.sharing_trip_seat_inventory;
create policy sharing_seat_inventory_customer_read
  on public.sharing_trip_seat_inventory for select to authenticated
  using (true);
grant select on public.sharing_trip_seat_inventory to authenticated;

-- Return vehicle identity with each date/area search result; no Service Area whitelist is used.
drop function if exists public.customer_list_available_sharing_trips();
create function public.customer_list_available_sharing_trips()
returns table (
  id uuid,
  pickup text,
  drop_location text,
  departure_at timestamptz,
  total_seats integer,
  available_seats integer,
  fare_per_seat numeric,
  pickup_district text,
  pickup_locality text,
  total_route_fare numeric,
  fare_cutoff_at timestamptz,
  fare_locked_at timestamptz,
  booked_seats integer,
  vehicle_name text,
  vehicle_category text
)
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  perform public.finalize_due_sharing_trip_fares(null);
  if not exists (select 1 from public.platform_service_settings
    where service_key = 'sharing_taxi' and enabled = true) then return; end if;
  return query
  select t.id,t.pickup,t.drop_location,t.departure_at,t.total_seats,t.available_seats,
    t.fare_per_seat,t.pickup_district,t.pickup_locality,t.total_route_fare,
    t.fare_cutoff_at,t.fare_locked_at,(t.total_seats-t.available_seats)::integer,
    coalesce(nullif(trim(concat_ws(' ',v.company,v.model)),''),nullif(trim(v.make_model),''),v.category),
    v.category
  from public.shared_taxi_trips t
  join public.driver_profiles dp on dp.user_id = t.driver_id
  join public.vehicles v on v.id = t.vehicle_id and v.driver_id = t.driver_id
  where t.status = 'scheduled' and t.available_seats > 0
    and t.fare_locked_at is null and t.departure_at > now() and t.fare_cutoff_at > now()
    and dp.verification_status = 'approved' and dp.online = true
    and v.active = true and v.verification_status = 'approved'
  order by t.departure_at asc;
end;
$function$;
revoke all on function public.customer_list_available_sharing_trips() from public, anon;
grant execute on function public.customer_list_available_sharing_trips() to authenticated;

-- Admin lists only active, approved vehicles whose RC passenger capacity has been verified.
create or replace function public.admin_list_vehicles_for_seat_layout()
returns table (
  vehicle_id uuid,
  driver_id uuid,
  category text,
  registration_number text,
  vehicle_name text,
  passenger_capacity integer,
  seat_layout jsonb
)
language plpgsql
security definer
set search_path = public, private, pg_temp
as $function$
begin
  if auth.uid() is null or not private.admin_has_permission('driver_verification') then
    raise exception 'Driver verification permission required';
  end if;
  return query
  select v.id, v.driver_id, v.category, v.registration_number,
    trim(concat_ws(' ', v.company, v.model, v.make_model)),
    v.rc_passenger_capacity,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'seat_code', s.seat_code, 'seat_zone', s.seat_zone,
        'row_number', s.row_number, 'position_label', s.position_label
      ) order by s.row_number, s.seat_code)
      from public.vehicle_seat_layouts s
      where s.vehicle_id = v.id and s.is_admin_approved = true
    ), '[]'::jsonb)
  from public.vehicles v
  where v.active = true and v.verification_status = 'approved'
    and v.rc_capacity_verified = true and v.rc_passenger_capacity is not null
  order by v.registration_number;
end;
$function$;

-- Admin saves the exact physical passenger seat arrangement after checking RC/vehicle.
-- The configured passenger layout may be lower than RC capacity (e.g. six usable seats
-- in a vehicle whose RC capacity is higher), but may never exceed verified RC capacity.
create or replace function public.admin_save_vehicle_seat_layout(
  p_vehicle_id uuid,
  p_seats jsonb
) returns integer
language plpgsql
security definer
set search_path = public, private, pg_temp
as $function$
declare
  v_capacity integer;
  v_count integer;
  v_distinct integer;
  v_invalid integer;
begin
  if auth.uid() is null or not private.admin_has_permission('driver_verification') then
    raise exception 'Driver verification permission required';
  end if;
  if p_vehicle_id is null or jsonb_typeof(p_seats) <> 'array' then
    raise exception 'Vehicle and seat layout array are required';
  end if;
  select rc_passenger_capacity into v_capacity
  from public.vehicles
  where id = p_vehicle_id and active = true
    and verification_status = 'approved' and rc_capacity_verified = true
  for update;
  if not found or v_capacity is null then
    raise exception 'Vehicle must be active, approved and RC passenger capacity verified';
  end if;
  select count(*), count(distinct upper(trim(coalesce(x->>'seat_code','')))),
    count(*) filter (where
      jsonb_typeof(x) <> 'object'
      or nullif(trim(x->>'seat_code'),'') is null
      or length(trim(x->>'seat_code')) > 12
      or coalesce(x->>'seat_zone','') not in ('front','middle','rear')
      or coalesce((x->>'row_number') ~ '^[1-9][0-9]*$', false) = false
      or nullif(trim(x->>'position_label'),'') is null
      or length(trim(coalesce(x->>'position_label',''))) > 40
    )
  into v_count, v_distinct, v_invalid
  from jsonb_array_elements(p_seats) x;
  if v_count > v_capacity then
    raise exception 'Seat layout count (%) cannot exceed verified RC passenger capacity (%)', v_count, v_capacity;
  end if;
  if v_count = 0 or v_count <> v_distinct or v_invalid > 0 then
    raise exception 'Seat layout has empty, duplicate or invalid seat definitions';
  end if;

  delete from public.vehicle_seat_layouts where vehicle_id = p_vehicle_id;
  insert into public.vehicle_seat_layouts(
    vehicle_id, seat_code, seat_zone, row_number, position_label,
    is_admin_approved, approved_by, approved_at
  )
  select p_vehicle_id, trim(x->>'seat_code'), x->>'seat_zone',
    (x->>'row_number')::integer, trim(x->>'position_label'), true, auth.uid(), now()
  from jsonb_array_elements(p_seats) x;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values(auth.uid(), 'sharing_vehicle_seat_layout_approved', 'vehicle', p_vehicle_id,
    jsonb_build_object('passenger_capacity',v_capacity,'seat_codes',
      (select jsonb_agg(trim(x->>'seat_code') order by trim(x->>'seat_code')) from jsonb_array_elements(p_seats) x)));
  return v_count;
end;
$function$;

-- A new Sharing trip can be published only when the exact Admin-approved layout exists.
create or replace function public.snapshot_approved_sharing_trip_seats()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare v_layout_count integer;
begin
  select count(*) into v_layout_count
  from public.vehicle_seat_layouts
  where vehicle_id = new.vehicle_id and is_admin_approved = true;
  if v_layout_count <> new.total_seats then
    raise exception 'Admin-approved physical seat layout missing or count differs from trip passenger seats';
  end if;
  insert into public.sharing_trip_seat_inventory(
    trip_id, seat_code, seat_zone, row_number, position_label, seat_status, surcharge_inr
  )
  select new.id, s.seat_code, s.seat_zone, s.row_number, s.position_label, 'available',
    case s.seat_zone when 'front' then 10 when 'middle' then 5 else 0 end
  from public.vehicle_seat_layouts s
  where s.vehicle_id = new.vehicle_id and s.is_admin_approved = true;
  return new;
end;
$function$;

drop trigger if exists trg_snapshot_approved_sharing_trip_seats on public.shared_taxi_trips;
create trigger trg_snapshot_approved_sharing_trip_seats
after insert on public.shared_taxi_trips
for each row execute function public.snapshot_approved_sharing_trip_seats();

-- Public-to-authenticated seat map returns no customer identity or booking details.
create or replace function public.customer_get_sharing_trip_seat_map(p_trip_id uuid)
returns table (
  seat_code text,
  seat_zone text,
  row_number integer,
  position_label text,
  seat_status text,
  surcharge_inr numeric
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $function$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if not exists (
    select 1 from public.shared_taxi_trips t
    where t.id = p_trip_id and t.status = 'scheduled'
      and t.departure_at > now() and t.available_seats > 0
  ) then raise exception 'Sharing trip is not available'; end if;
  return query
  select i.seat_code, i.seat_zone, i.row_number, i.position_label,
    i.seat_status, i.surcharge_inr
  from public.sharing_trip_seat_inventory i
  where i.trip_id = p_trip_id
  order by i.row_number, i.seat_code;
end;
$function$;

-- Keep the existing booking contract, home-pickup advance, notification and audit flow,
-- but remove the legacy 91-Service-Area whitelist for Outstation Sharing routes.
create or replace function public.book_sharing_seats(
  p_trip_id uuid,
  p_seats integer,
  p_pickup_option text default 'self',
  p_home_pickup_address text default null
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_trip public.shared_taxi_trips%rowtype;
  v_booking_id uuid;
  v_estimated_amount numeric;
  v_option text := lower(trim(coalesce(p_pickup_option,'self')));
  v_address text := nullif(trim(p_home_pickup_address),'');
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_seats is null or p_seats <= 0 or p_seats > 12 then raise exception 'Select 1 to 12 seats'; end if;
  if v_option not in ('self','home') then raise exception 'Pickup option must be self or home'; end if;
  if v_option = 'home' and v_address is null then raise exception 'Home Pickup address is required'; end if;
  if v_option = 'home' and length(v_address) > 300 then raise exception 'Home Pickup address is too long'; end if;
  if not exists (select 1 from public.profiles p where p.id = auth.uid()) then raise exception 'Customer profile not found'; end if;

  perform public.finalize_due_sharing_trip_fares(p_trip_id);
  select t.* into v_trip
  from public.shared_taxi_trips t
  join public.driver_profiles dp on dp.user_id = t.driver_id
  join public.vehicles v on v.id = t.vehicle_id and v.driver_id = t.driver_id
  where t.id = p_trip_id and t.driver_id <> auth.uid()
    and t.status = 'scheduled' and t.fare_locked_at is null
    and t.fare_cutoff_at > now() and t.departure_at > now() + interval '2 hours'
    and t.available_seats >= p_seats
    and dp.verification_status = 'approved' and dp.online = true
    and v.active = true and v.verification_status = 'approved'
  for update of t;
  if not found then
    raise exception 'Sharing trip unavailable: cutoff, 2-hour booking window, driver, vehicle or seat availability check failed';
  end if;
  if v_option = 'home' and v_trip.departure_at < now() + interval '2 hours' then
    raise exception 'Home Pickup कम-से-कम 2 घंटे पहले चुनना जरूरी है';
  end if;

  update public.shared_taxi_trips
  set available_seats = available_seats - p_seats
  where id = v_trip.id and status = 'scheduled'
    and fare_locked_at is null and available_seats >= p_seats
  returning * into v_trip;
  if not found then raise exception 'चुनी हुई सीटें अभी उपलब्ध नहीं हैं। Refresh करें।'; end if;

  v_estimated_amount := round(v_trip.total_route_fare / v_trip.total_seats, 2) * p_seats;
  insert into public.shared_taxi_bookings(
    trip_id, customer_id, seats_booked, amount, status, pickup_option,
    home_pickup_address, home_pickup_advance, advance_payment_status,
    advance_refund_status, advance_refund_due
  ) values (
    v_trip.id, auth.uid(), p_seats, v_estimated_amount, 'pending', v_option,
    case when v_option = 'home' then v_address else null end,
    case when v_option = 'home' then 100 else 0 end,
    case when v_option = 'home' then 'pending' else 'not_required' end,
    'not_applicable', 0
  ) returning id into v_booking_id;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values(auth.uid(), 'sharing_seats_requested', 'shared_taxi_booking', v_booking_id,
    jsonb_build_object('trip_id',v_trip.id,'seats',p_seats,'pickup_option',v_option,
      'home_pickup_advance',case when v_option='home' then 100 else 0 end,
      'total_route_fare',v_trip.total_route_fare,'fare_cutoff_at',v_trip.fare_cutoff_at,
      'available_seats_after_request',v_trip.available_seats));
  return v_booking_id;
end;
$function$;

create or replace function public.book_sharing_seat_numbers(
  p_trip_id uuid,
  p_seat_codes text[],
  p_pickup_option text default 'self',
  p_home_pickup_address text default null
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_booking_id uuid;
  v_count integer;
  v_distinct_count integer;
  v_updated integer;
  v_surcharge numeric;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_seat_codes is null or cardinality(p_seat_codes) < 1 then raise exception 'कम-से-कम एक सीट चुनें।'; end if;
  select count(*), count(distinct trim(x)) into v_count, v_distinct_count
  from unnest(p_seat_codes) as x;
  if v_count <> v_distinct_count or exists (
    select 1 from unnest(p_seat_codes) x where trim(coalesce(x,'')) = ''
  ) then raise exception 'Seat selection invalid or duplicated'; end if;

  -- Locking the trip serializes every seat-number booking on this trip.
  perform 1 from public.shared_taxi_trips where id = p_trip_id for update;
  if not found then raise exception 'Sharing trip not found'; end if;
  if (select count(*) from public.sharing_trip_seat_inventory i
      where i.trip_id = p_trip_id and i.seat_code = any(p_seat_codes)
        and i.seat_status = 'available') <> v_count then
    raise exception 'आपकी चुनी हुई एक या अधिक सीटें उपलब्ध नहीं हैं। Refresh करें।';
  end if;

  v_booking_id := public.book_sharing_seats(p_trip_id, v_count, p_pickup_option, p_home_pickup_address);
  update public.sharing_trip_seat_inventory
  set seat_status = 'pending', booking_id = v_booking_id, updated_at = now()
  where trip_id = p_trip_id and seat_code = any(p_seat_codes) and seat_status = 'available';
  get diagnostics v_updated = row_count;
  if v_updated <> v_count then raise exception 'Seat allocation conflict; transaction rolled back'; end if;

  select coalesce(sum(surcharge_inr),0) into v_surcharge
  from public.sharing_trip_seat_inventory
  where trip_id = p_trip_id and booking_id = v_booking_id;
  update public.shared_taxi_bookings set amount = amount + v_surcharge where id = v_booking_id;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values(auth.uid(), 'sharing_seat_numbers_assigned', 'shared_taxi_booking', v_booking_id,
    jsonb_build_object('trip_id',p_trip_id,'seat_codes',to_jsonb(p_seat_codes),'seat_surcharge',v_surcharge));
  return v_booking_id;
end;
$function$;

-- Fare cutoff keeps the existing seat-distribution formula and adds the approved seat-zone surcharge.
-- Front +₹10, Middle +₹5, Rear +₹0 is additional to the full route fare paid to the driver.
create or replace function public.finalize_due_sharing_trip_fares(p_trip_id uuid default null)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_trip record;
  v_booked_seats integer;
  v_pending_seats integer;
  v_final_rate numeric;
  v_finalized integer := 0;
begin
  for v_trip in
    select t.id, t.total_route_fare
    from public.shared_taxi_trips t
    where t.fare_locked_at is null and t.fare_cutoff_at <= now()
      and t.status in ('scheduled','started')
      and (p_trip_id is null or t.id = p_trip_id)
    order by t.fare_cutoff_at, t.id for update of t
  loop
    select coalesce(sum(b.seats_booked),0)::integer into v_pending_seats
    from public.shared_taxi_bookings b
    where b.trip_id = v_trip.id and b.status = 'pending';

    update public.shared_taxi_bookings set status = 'cancelled'
    where trip_id = v_trip.id and status = 'pending';
    if v_pending_seats > 0 then
      update public.shared_taxi_trips
      set available_seats = least(total_seats, available_seats + v_pending_seats)
      where id = v_trip.id;
    end if;

    select coalesce(sum(b.seats_booked),0)::integer into v_booked_seats
    from public.shared_taxi_bookings b
    where b.trip_id = v_trip.id and b.status = 'confirmed';

    if v_booked_seats > 0 then
      v_final_rate := v_trip.total_route_fare / v_booked_seats;
      with ordered_bookings as (
        select b.id, b.seats_booked,
          sum(b.seats_booked) over (order by b.created_at,b.id rows unbounded preceding) as seats_through,
          sum(b.seats_booked) over (order by b.created_at,b.id rows between unbounded preceding and 1 preceding) as seats_before
        from public.shared_taxi_bookings b
        where b.trip_id = v_trip.id and b.status = 'confirmed'
      )
      update public.shared_taxi_bookings b
      set amount = round(v_trip.total_route_fare * o.seats_through / v_booked_seats,2)
        - round(v_trip.total_route_fare * coalesce(o.seats_before,0) / v_booked_seats,2)
        + coalesce((select sum(i.surcharge_inr) from public.sharing_trip_seat_inventory i where i.booking_id = b.id),0)
      from ordered_bookings o where b.id = o.id;

      update public.shared_taxi_trips
      set fare_per_seat = round(v_final_rate,2), fare_locked_seats = v_booked_seats, fare_locked_at = now()
      where id = v_trip.id and fare_locked_at is null;
    else
      update public.shared_taxi_trips
      set fare_per_seat = 0, fare_locked_seats = 0, fare_locked_at = now()
      where id = v_trip.id and fare_locked_at is null;
    end if;
    v_finalized := v_finalized + 1;
  end loop;
  return v_finalized;
end;
$function$;

-- Booking INSERT trigger already sends notifications; correct its customer text so a pending
-- driver decision is not falsely described as a confirmed booking.
create or replace function public.notify_sharing_taxi_activity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_driver_id uuid; v_title text; v_body text; v_row record;
  v_pickup text; v_drop text; v_trip_status text;
begin
  if tg_table_name = 'shared_taxi_bookings' then
    if tg_op = 'INSERT' then
      select t.driver_id,t.pickup,t.drop_location into v_driver_id,v_pickup,v_drop
      from public.shared_taxi_trips t where t.id = new.trip_id;
      if v_driver_id is not null then
        insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
        values(v_driver_id,'नई Sharing Taxi Booking / New passenger booking',
          'Passenger ने '||new.seats_booked::text||' सीट की रिक्वेस्ट भेजी है। '||coalesce(v_pickup,'')||' → '||coalesce(v_drop,''),
          'shared_taxi_trip',new.trip_id,jsonb_build_object('booking_id',new.id,'trip_id',new.trip_id,'seats',new.seats_booked));
      end if;
      insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
      values(new.customer_id,'Sharing Taxi Request Sent / सीट रिक्वेस्ट भेजी गई',
        'आपकी '||new.seats_booked::text||' सीट की रिक्वेस्ट ड्राइवर को भेजी गई है। ड्राइवर की मंजूरी के बाद सीट Confirm होगी।',
        'shared_taxi_booking',new.id,jsonb_build_object('booking_id',new.id,'trip_id',new.trip_id,'status','pending'));
    elsif tg_op = 'UPDATE' and new.status is distinct from old.status and new.status = 'cancelled' then
      select t.driver_id,t.status,t.pickup,t.drop_location into v_driver_id,v_trip_status,v_pickup,v_drop
      from public.shared_taxi_trips t where t.id = new.trip_id;
      if v_driver_id is not null and v_trip_status <> 'cancelled' then
        insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
        values(v_driver_id,'Sharing Taxi Booking Cancelled / Passenger ने बुकिंग रद्द की',
          'Passenger ने '||old.seats_booked::text||' सीट की Booking रद्द की है। '||coalesce(v_pickup,'')||' → '||coalesce(v_drop,''),
          'shared_taxi_trip',new.trip_id,jsonb_build_object('booking_id',new.id,'trip_id',new.trip_id));
      end if;
      insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
      values(new.customer_id,'आपकी Sharing Taxi Booking रद्द हुई / Booking cancelled',
        'आपकी Sharing Taxi Booking रद्द हो गई है।',
        'shared_taxi_booking',new.id,jsonb_build_object('booking_id',new.id,'trip_id',new.trip_id));
    end if;
    return new;
  elsif tg_table_name = 'shared_taxi_trips' then
    if tg_op = 'UPDATE' and new.status is distinct from old.status then
      v_title := case new.status when 'started' then 'Sharing Taxi Trip Started / यात्रा शुरू'
        when 'completed' then 'Sharing Taxi Trip Completed / यात्रा पूरी'
        when 'cancelled' then 'Sharing Taxi Trip Cancelled / यात्रा रद्द'
        else 'Sharing Taxi Trip Updated / यात्रा अपडेट' end;
      v_body := case new.status when 'started' then 'आपकी Sharing Taxi यात्रा शुरू हो गई है।'
        when 'completed' then 'आपकी Sharing Taxi यात्रा पूरी हो गई है।'
        when 'cancelled' then 'Driver ने Emergency के कारण Sharing Taxi Trip रद्द की है। कृपया दूसरी यात्रा चुनें।'
        else 'आपकी Sharing Taxi Trip अपडेट हुई है।' end;
      for v_row in select b.id booking_id,b.customer_id from public.shared_taxi_bookings b
        where b.trip_id = new.id and b.status = 'confirmed'
      loop
        insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
        values(v_row.customer_id,v_title,v_body||' '||coalesce(new.pickup,'')||' → '||coalesce(new.drop_location,''),
          'shared_taxi_booking',v_row.booking_id,jsonb_build_object('booking_id',v_row.booking_id,'trip_id',new.id,'trip_status',new.status));
      end loop;
    end if;
    return new;
  end if;
  return new;
end;
$function$;

-- Accept => pending seats become confirmed. Reject/cancel before departure => release.
create or replace function public.sync_sharing_seat_inventory_booking_status()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare v_can_release boolean;
begin
  if new.status is distinct from old.status then
    if new.status = 'confirmed' then
      update public.sharing_trip_seat_inventory
      set seat_status = 'confirmed', updated_at = now()
      where booking_id = new.id and seat_status = 'pending';
    elsif new.status = 'cancelled' then
      select (t.status = 'scheduled' and t.driver_departed_at is null and t.driver_arrived_at is null)
      into v_can_release
      from public.shared_taxi_trips t where t.id = new.trip_id;
      if coalesce(v_can_release,false) then
        update public.sharing_trip_seat_inventory
        set seat_status = 'available', booking_id = null, updated_at = now()
        where booking_id = new.id and seat_status in ('pending','confirmed');
      else
        update public.sharing_trip_seat_inventory
        set seat_status = 'closed', updated_at = now()
        where booking_id = new.id and seat_status = 'pending';
      end if;
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_sync_sharing_seat_inventory_booking_status on public.shared_taxi_bookings;
create trigger trg_sync_sharing_seat_inventory_booking_status
after update of status on public.shared_taxi_bookings
for each row execute function public.sync_sharing_seat_inventory_booking_status();

revoke all on function public.admin_list_vehicles_for_seat_layout() from public, anon;
revoke all on function public.admin_save_vehicle_seat_layout(uuid,jsonb) from public, anon;
revoke all on function public.customer_get_sharing_trip_seat_map(uuid) from public, anon;
revoke all on function public.book_sharing_seats(uuid,integer,text,text) from public, anon;
revoke all on function public.book_sharing_seat_numbers(uuid,text[],text,text) from public, anon;
revoke all on function public.snapshot_approved_sharing_trip_seats() from public, anon, authenticated;
revoke all on function public.sync_sharing_seat_inventory_booking_status() from public, anon, authenticated;
grant execute on function public.admin_list_vehicles_for_seat_layout() to authenticated;
grant execute on function public.admin_save_vehicle_seat_layout(uuid,jsonb) to authenticated;
grant execute on function public.customer_get_sharing_trip_seat_map(uuid) to authenticated;
-- Count-only booking must not be callable by clients: it bypasses physical seat allocation.
-- The seat-number SECURITY DEFINER RPC calls it internally as the function owner.
revoke all on function public.book_sharing_seats(uuid,integer,text,text) from public, anon, authenticated;
grant execute on function public.book_sharing_seat_numbers(uuid,text[],text,text) to authenticated;

-- Realtime seat status updates for subscribed clients.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime' and schemaname = 'public'
         and tablename = 'sharing_trip_seat_inventory'
     ) then
    alter publication supabase_realtime add table public.sharing_trip_seat_inventory;
  end if;
end $$;



-- Use the Admin-approved physical seat count for a trip, which may be lower than RC capacity.
-- This supports vehicles whose RC allows more seats than the safe operational passenger layout.
create or replace function public.create_sharing_trip_from_approved_seat_layout(
  p_vehicle_id uuid,
  p_pickup text,
  p_drop_location text,
  p_departure_at timestamptz,
  p_total_seats integer,
  p_distance_km numeric,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_drop_latitude double precision,
  p_drop_longitude double precision,
  p_pickup_place_id text,
  p_drop_place_id text,
  p_pickup_service_area_id uuid default null
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_layout_count integer;
  v_rc_capacity integer;
  v_trip_id uuid;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  select v.rc_passenger_capacity into v_rc_capacity
  from public.vehicles v
  where v.id = p_vehicle_id and v.driver_id = auth.uid()
    and v.active = true and v.verification_status = 'approved'
    and v.rc_capacity_verified = true
  for update;
  if not found or v_rc_capacity is null then
    raise exception 'Active approved vehicle with verified RC passenger capacity is required';
  end if;
  select count(*)::integer into v_layout_count
  from public.vehicle_seat_layouts s
  where s.vehicle_id = p_vehicle_id and s.is_admin_approved = true;
  if v_layout_count < 1 then
    raise exception 'Admin-approved physical passenger seat layout is required before publishing this trip';
  end if;
  if v_layout_count > v_rc_capacity then
    raise exception 'Admin-approved seat layout exceeds verified RC passenger capacity';
  end if;
  -- Ignore the client-provided p_total_seats. Server derives the trip capacity from approved seats.
  v_trip_id := public.create_sharing_trip(
    p_vehicle_id, p_pickup, p_drop_location, p_departure_at, v_layout_count,
    p_distance_km, p_pickup_latitude, p_pickup_longitude,
    p_drop_latitude, p_drop_longitude, p_pickup_place_id, p_drop_place_id,
    p_pickup_service_area_id
  );
  return v_trip_id;
end;
$function$;
revoke all on function public.create_sharing_trip_from_approved_seat_layout(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) from public, anon;
grant execute on function public.create_sharing_trip_from_approved_seat_layout(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) to authenticated;

notify pgrst, 'reload schema';

commit;

-- Devbhoomi Safar v253 — seat-number booking RPC (DRAFT ONLY)
-- Depends on 20261207_sharing_seat_layout_parcel_capacity_v253_draft.sql
-- Do not apply to production until reviewed and paired with RLS/grants + QA.
begin;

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
  v_trip public.shared_taxi_trips%rowtype;
  v_count integer;
  v_distinct_count integer;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_seat_codes is null or cardinality(p_seat_codes) < 1 then
    raise exception 'कम-से-कम एक सीट चुनें।';
  end if;
  select count(*), count(distinct trim(x))
    into v_count, v_distinct_count
  from unnest(p_seat_codes) as x;
  if v_count <> v_distinct_count or exists (
    select 1 from unnest(p_seat_codes) x where trim(coalesce(x,'')) = ''
  ) then raise exception 'Seat selection invalid or duplicated'; end if;

  -- Serialize requests for this trip before validating its seat inventory.
  select * into v_trip from public.shared_taxi_trips
    where id = p_trip_id for update;
  if not found or v_trip.departure_at <= now() or v_trip.fare_cutoff_at <= now()
     or v_trip.status <> 'scheduled' or v_trip.fare_locked_at is not null then
    raise exception 'यह Sharing Trip अब बुकिंग के लिए उपलब्ध नहीं है।';
  end if;

  if (select count(*) from public.sharing_trip_seat_inventory i
      where i.trip_id = p_trip_id and i.seat_code = any(p_seat_codes)
        and i.seat_status = 'available') <> v_count then
    raise exception 'आपकी चुनी हुई एक या अधिक सीटें उपलब्ध नहीं हैं। Refresh करें।';
  end if;

  -- Existing, production-tested validation remains authoritative for driver approval,
  -- vehicle approval, service area, pickup rules, advance and notifications.
  v_booking_id := public.book_sharing_seats(
    p_trip_id, v_count, p_pickup_option, p_home_pickup_address
  );

  update public.sharing_trip_seat_inventory
     set seat_status = 'pending', booking_id = v_booking_id, updated_at = now()
   where trip_id = p_trip_id and seat_code = any(p_seat_codes)
     and seat_status = 'available';
  if not found then raise exception 'Seat allocation failed; booking rolled back.'; end if;

  update public.shared_taxi_bookings
     set amount = amount + coalesce((
       select sum(i.surcharge_inr) from public.sharing_trip_seat_inventory i
       where i.trip_id = p_trip_id and i.booking_id = v_booking_id
     ),0)
   where id = v_booking_id;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values(auth.uid(), 'sharing_seat_numbers_assigned', 'shared_taxi_booking', v_booking_id,
    jsonb_build_object('trip_id',p_trip_id,'seat_codes',to_jsonb(p_seat_codes)));
  return v_booking_id;
end;
$function$;

-- Keep seat inventory in sync with the existing driver accept/reject and customer cancel RPCs.
create or replace function public.sync_sharing_seat_inventory_booking_status()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
begin
  if new.status is distinct from old.status then
    if new.status in ('confirmed','accepted') then
      update public.sharing_trip_seat_inventory
         set seat_status='confirmed', updated_at=now()
       where booking_id=new.id and seat_status='pending';
    elsif new.status in ('cancelled','rejected','declined') then
      update public.sharing_trip_seat_inventory
         set seat_status='available', booking_id=null, updated_at=now()
       where booking_id=new.id and seat_status='pending';
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_sync_sharing_seat_inventory_booking_status on public.shared_taxi_bookings;
create trigger trg_sync_sharing_seat_inventory_booking_status
after update of status on public.shared_taxi_bookings
for each row execute function public.sync_sharing_seat_inventory_booking_status();

revoke all on function public.book_sharing_seat_numbers(uuid,text[],text,text) from public;
-- Explicit authenticated grant is intentionally deferred to the security/RLS review migration.
commit;

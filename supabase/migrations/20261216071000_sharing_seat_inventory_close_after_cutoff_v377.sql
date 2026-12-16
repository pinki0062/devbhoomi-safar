create or replace function public.sync_sharing_seat_inventory_booking_status()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare v_can_release boolean;
begin
  if new.status is distinct from old.status then
    if new.status='confirmed' then
      update public.sharing_trip_seat_inventory
      set seat_status='confirmed',updated_at=now()
      where booking_id=new.id and seat_status='pending';
    elsif new.status='cancelled' then
      select (t.status='scheduled' and t.departure_at>now()
        and t.fare_locked_at is null
        and t.driver_departed_at is null and t.driver_arrived_at is null)
      into v_can_release
      from public.shared_taxi_trips t where t.id=new.trip_id;
      if coalesce(v_can_release,false) then
        update public.sharing_trip_seat_inventory
        set seat_status='available',booking_id=null,updated_at=now()
        where booking_id=new.id and seat_status in('pending','confirmed');
      else
        update public.sharing_trip_seat_inventory
        set seat_status='closed',updated_at=now()
        where booking_id=new.id and seat_status in('pending','confirmed');
      end if;
    end if;
  end if;
  return new;
end;
$function$;

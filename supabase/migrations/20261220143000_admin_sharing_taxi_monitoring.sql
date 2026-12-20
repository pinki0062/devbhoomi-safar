-- Admin oversight for Sharing Taxi bookings and trips.
-- Existing sharing tables are reused; no duplicate booking schema is added.
create or replace function public.admin_list_sharing_taxi_bookings()
returns table (
  booking_id uuid,
  trip_id uuid,
  booking_status text,
  trip_status text,
  pickup text,
  drop_location text,
  departure_at timestamptz,
  created_at timestamptz,
  customer_id uuid,
  customer_name text,
  customer_phone text,
  driver_id uuid,
  driver_name text,
  driver_phone text,
  vehicle_id uuid,
  vehicle_model text,
  vehicle_registration text,
  seats_booked integer,
  amount numeric,
  fare_per_seat numeric,
  total_route_fare numeric,
  total_seats integer,
  available_seats integer,
  pickup_option text,
  home_pickup_address text,
  home_pickup_advance numeric,
  advance_payment_status text,
  advance_refund_status text,
  advance_refund_due numeric,
  driver_cancellation_reason text
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('booking_management') then
    raise exception 'Booking management permission required' using errcode = '42501';
  end if;

  return query
    select b.id, t.id, b.status, t.status, t.pickup, t.drop_location, t.departure_at,
           coalesce(b.created_at,t.created_at),
           b.customer_id, coalesce(cp.full_name,'—'), coalesce(cp.phone,''),
           t.driver_id, coalesce(dp.full_name,'—'), coalesce(dp.phone,''),
           t.vehicle_id, coalesce(v.make_model,'—'), coalesce(v.registration_number,''),
           b.seats_booked, b.amount, t.fare_per_seat, t.total_route_fare,
           t.total_seats, t.available_seats, b.pickup_option, b.home_pickup_address,
           b.home_pickup_advance, b.advance_payment_status, b.advance_refund_status,
           b.advance_refund_due, t.driver_cancellation_reason
    from public.shared_taxi_trips t
    left join public.shared_taxi_bookings b on b.trip_id=t.id
    left join public.profiles cp on cp.id=b.customer_id
    left join public.profiles dp on dp.id=t.driver_id
    left join public.vehicles v on v.id=t.vehicle_id
    order by t.departure_at desc nulls last, b.created_at desc nulls last
    limit 1000;
end;
$$;

revoke all on function public.admin_list_sharing_taxi_bookings() from public, anon;
grant execute on function public.admin_list_sharing_taxi_bookings() to authenticated;

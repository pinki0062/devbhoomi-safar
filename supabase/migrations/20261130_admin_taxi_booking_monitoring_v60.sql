create or replace function public.admin_list_taxi_bookings()
returns table(
  booking_id uuid, booking_type text, booking_status text, pickup text, drop_location text,
  scheduled_at timestamptz, created_at timestamptz, vehicle_category text, fare_quote numeric,
  final_fare numeric, customer_id uuid, customer_name text, customer_phone text,
  driver_id uuid, driver_name text, driver_phone text, driver_online boolean,
  driver_verification_status text, vehicle_id uuid, vehicle_model text,
  vehicle_registration text, pickup_locality text
)
language plpgsql stable security definer
set search_path to 'public','private','pg_temp'
as $function$
begin
  if auth.uid() is null or not private.admin_has_permission('booking_management') then
    raise exception 'Booking management permission required';
  end if;
  return query
  select b.id,b.booking_type,b.status,b.pickup,b.drop_location,b.scheduled_at,b.created_at,
    b.vehicle_category,b.fare_quote,b.final_fare,cp.id,cp.full_name,cp.phone,
    dp.user_id,dr.full_name,dr.phone,dp.online,dp.verification_status,
    v.id,v.make_model,v.registration_number,nullif(b.fare_snapshot->>'pickup_locality','')
  from public.bookings b
  left join public.profiles cp on cp.id=b.customer_id
  left join public.driver_profiles dp on dp.user_id=b.driver_id
  left join public.profiles dr on dr.id=dp.user_id
  left join public.vehicles v on v.id=b.vehicle_id
  order by b.created_at desc limit 500;
end;
$function$;
revoke all on function public.admin_list_taxi_bookings() from public,anon;
grant execute on function public.admin_list_taxi_bookings() to authenticated;

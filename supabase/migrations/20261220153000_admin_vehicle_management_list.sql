-- Full vehicle inventory for Admin vehicle/Scooter/Bike management.
create or replace function public.admin_list_vehicle_management()
returns table (
  vehicle_id uuid,
  driver_id uuid,
  driver_name text,
  driver_phone text,
  category text,
  make_model text,
  registration_number text,
  seats integer,
  rc_passenger_capacity integer,
  active boolean,
  verification_status text,
  review_note text,
  fuel_type text
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('driver_verification') then
    raise exception 'Driver verification permission required' using errcode = '42501';
  end if;
  return query
    select v.id,v.driver_id,coalesce(p.full_name,'—'),coalesce(p.phone,''),
           v.category,v.make_model,v.registration_number,v.seats,v.rc_passenger_capacity,
           v.active,v.verification_status,v.review_note,v.fuel_type
    from public.vehicles v
    left join public.profiles p on p.id=v.driver_id
    order by case when v.verification_status='pending' then 0 when v.verification_status='approved' then 1 else 2 end,
             v.created_at desc;
end;
$$;

revoke all on function public.admin_list_vehicle_management() from public, anon;
grant execute on function public.admin_list_vehicle_management() to authenticated;

-- Admin vehicle inventory listing for the existing vehicle records.
-- Replace the earlier migration's incompatible RETURNS TABLE contract before recreating it.
-- Read-only list; approval and RC review continue through the existing secured workflows.
DROP FUNCTION IF EXISTS public.admin_list_vehicle_management();

create or replace function public.admin_list_vehicle_management()
returns table (
  vehicle_id uuid,
  category text,
  make_model text,
  registration_number text,
  driver_name text,
  driver_phone text,
  verification_status text,
  active boolean,
  seats integer,
  rc_passenger_capacity integer,
  fuel_type text,
  review_note text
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
    select
      v.id,
      v.category,
      v.make_model,
      v.registration_number,
      coalesce(p.full_name, '—'),
      coalesce(p.phone, ''),
      v.verification_status,
      v.active,
      v.seats,
      v.rc_passenger_capacity,
      v.fuel_type,
      v.review_note
    from public.vehicles v
    left join public.profiles p on p.id = v.driver_id
    order by
      case when v.verification_status = 'pending' then 0
           when v.verification_status = 'approved' then 1
           else 2 end,
      v.created_at desc;
end;
$$;

revoke all on function public.admin_list_vehicle_management() from public, anon;
grant execute on function public.admin_list_vehicle_management() to authenticated;

-- Expand Admin Safety Center list to include customer and driver SOS details.
-- Existing function signature is recreated with additional return columns; callers
-- that select named fields continue to receive the existing fields plus metadata.

drop function if exists public.admin_list_sos_incidents(integer);

create function public.admin_list_sos_incidents(p_limit integer default 100)
returns table (
  incident_id uuid,
  customer_id uuid,
  customer_name text,
  customer_phone text,
  booking_id uuid,
  status text,
  source text,
  user_note text,
  admin_note text,
  assigned_to uuid,
  location_latitude double precision,
  location_longitude double precision,
  location_accuracy_meters double precision,
  created_at timestamptz,
  acknowledged_at timestamptz,
  resolved_at timestamptz,
  actor_id uuid,
  actor_role text,
  driver_id uuid,
  driver_name text,
  driver_phone text,
  vehicle_id uuid,
  vehicle_registration text,
  owner_id uuid,
  owner_name text,
  trip_id uuid,
  trip_pickup text,
  trip_drop_location text,
  trip_departure_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('complaints') then
    raise exception 'Safety management permission required' using errcode = '42501';
  end if;

  return query
    select
      si.id,
      si.customer_id,
      coalesce(cp.full_name, dp.full_name, 'Unknown'),
      coalesce(cp.phone, dp.phone, ''),
      si.booking_id,
      si.status,
      si.source,
      si.user_note,
      si.admin_note,
      si.assigned_to,
      si.location_latitude,
      si.location_longitude,
      si.location_accuracy_meters,
      si.created_at,
      si.acknowledged_at,
      si.resolved_at,
      coalesce(si.actor_id, si.customer_id, si.driver_id),
      case
        when si.source = 'driver_sos' then 'driver'
        when si.customer_id is not null then 'customer'
        else 'unknown'
      end,
      si.driver_id,
      dp.full_name,
      dp.phone,
      si.vehicle_id,
      coalesce(si.vehicle_registration_snapshot, v.registration_number),
      si.owner_id,
      op.full_name,
      si.trip_id,
      st.pickup,
      st.drop_location,
      st.departure_at
    from public.sos_incidents si
    left join public.profiles cp on cp.id = si.customer_id
    left join public.profiles dp on dp.id = si.driver_id
    left join public.vehicles v on v.id = si.vehicle_id
    left join public.vehicle_owner_profiles op on op.user_id = si.owner_id
    left join public.shared_taxi_trips st on st.id = si.trip_id
    order by case when si.status in ('open','acknowledged') then 0 else 1 end,
             si.created_at desc
    limit greatest(1, least(coalesce(p_limit,100),300));
end;
$$;

revoke all on function public.admin_list_sos_incidents(integer) from public, anon;
grant execute on function public.admin_list_sos_incidents(integer) to authenticated;

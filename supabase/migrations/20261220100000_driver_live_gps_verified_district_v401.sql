-- Driver live GPS district resolution foundation. Branch-only migration; do not apply to production without approval.
alter table public.driver_live_presence
  add column if not exists district text,
  add column if not exists district_verified_at timestamptz,
  add column if not exists district_verified_latitude double precision,
  add column if not exists district_verified_longitude double precision;

create or replace function public.driver_upsert_prebooking_presence_with_district(
  p_latitude double precision,
  p_longitude double precision,
  p_accuracy_meters double precision default null,
  p_district text default null
)
returns jsonb
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_driver uuid := auth.uid();
  v_district text := nullif(trim(p_district),'');
begin
  if v_driver is null then raise exception 'Authentication required'; end if;
  if p_latitude is null or p_longitude is null
     or p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then
    raise exception 'Valid GPS coordinates required';
  end if;
  if p_accuracy_meters is not null and (p_accuracy_meters < 0 or p_accuracy_meters > 1000) then
    raise exception 'GPS accuracy is outside the allowed range';
  end if;
  if v_district is null or length(v_district)>100 then
    raise exception 'A verified Uttarakhand district is required';
  end if;
  if not exists (
    select 1 from public.service_areas sa
    where lower(trim(sa.district))=lower(v_district)
  ) then
    raise exception 'GPS district does not match a known Uttarakhand district';
  end if;
  if not exists (
    select 1 from public.driver_profiles dp
    where dp.user_id=v_driver and dp.verification_status='approved' and dp.online=true
  ) then raise exception 'Only approved online drivers can share availability'; end if;
  if not exists (
    select 1 from public.vehicles v
    where v.driver_id=v_driver and v.active=true and v.verification_status='approved'
  ) then raise exception 'An approved active vehicle is required'; end if;

  insert into public.driver_live_presence(driver_id,latitude,longitude,accuracy_meters,district,district_verified_at,district_verified_latitude,district_verified_longitude,updated_at)
  values(v_driver,p_latitude,p_longitude,p_accuracy_meters,v_district,now(),p_latitude,p_longitude,now())
  on conflict(driver_id) do update
    set latitude=excluded.latitude,
        longitude=excluded.longitude,
        accuracy_meters=excluded.accuracy_meters,
        district=excluded.district,
        district_verified_at=excluded.district_verified_at,
        district_verified_latitude=excluded.district_verified_latitude,
        district_verified_longitude=excluded.district_verified_longitude,
        updated_at=now();
  return jsonb_build_object('saved',true,'district',v_district,'updated_at',now());
end;
$$;

revoke all on function public.driver_upsert_prebooking_presence_with_district(double precision,double precision,double precision,text) from public,anon;
revoke execute on function public.driver_upsert_prebooking_presence_with_district(double precision,double precision,double precision,text) from authenticated;
grant execute on function public.driver_upsert_prebooking_presence_with_district(double precision,double precision,double precision,text) to service_role;

-- Prevent the older GPS-only RPC from updating availability without a verified district.
revoke execute on function public.driver_upsert_prebooking_presence(double precision,double precision,double precision) from public,anon,authenticated;

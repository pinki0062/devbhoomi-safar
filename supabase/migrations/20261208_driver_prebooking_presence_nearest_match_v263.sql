-- v263: Secure pre-booking driver GPS presence and nearest eligible driver lookup.
create table if not exists public.driver_live_presence (
  driver_id uuid primary key references public.driver_profiles(user_id) on delete cascade,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_meters double precision,
  updated_at timestamptz not null default now()
);
alter table public.driver_live_presence enable row level security;
revoke all on public.driver_live_presence from anon, authenticated;
grant select, insert, update, delete on public.driver_live_presence to service_role;

create or replace function public.driver_upsert_prebooking_presence(p_latitude double precision,p_longitude double precision,p_accuracy_meters double precision default null)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_driver uuid := auth.uid();
begin
 if v_driver is null then raise exception 'Authentication required'; end if;
 if p_latitude is null or p_longitude is null or p_latitude not between -90 and 90 or p_longitude not between -180 and 180 then raise exception 'Valid GPS coordinates required'; end if;
 if not exists(select 1 from public.driver_profiles dp where dp.user_id=v_driver and dp.verification_status='approved' and dp.online=true) then raise exception 'Only approved online drivers can share availability'; end if;
 if not exists(select 1 from public.vehicles v where v.driver_id=v_driver and v.active=true and v.verification_status='approved') then raise exception 'An approved active vehicle is required'; end if;
 insert into public.driver_live_presence(driver_id,latitude,longitude,accuracy_meters,updated_at) values(v_driver,p_latitude,p_longitude,p_accuracy_meters,now())
 on conflict(driver_id) do update set latitude=excluded.latitude,longitude=excluded.longitude,accuracy_meters=excluded.accuracy_meters,updated_at=now();
 return jsonb_build_object('saved',true,'updated_at',now());
end; $$;

create or replace function public.driver_clear_prebooking_presence()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 delete from public.driver_live_presence where driver_id=auth.uid();
 return jsonb_build_object('cleared',true);
end; $$;

create or replace function public.customer_find_nearest_taxi_drivers(p_pickup_latitude double precision,p_pickup_longitude double precision,p_vehicle_category text,p_terrain text)
returns table(vehicle_id uuid,driver_id uuid,vehicle_category text,distance_km numeric,rate_per_km numeric,terrain text,presence_updated_at timestamptz)
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if p_pickup_latitude is null or p_pickup_longitude is null or p_pickup_latitude not between -90 and 90 or p_pickup_longitude not between -180 and 180 then raise exception 'Valid pickup GPS coordinates required'; end if;
 if lower(coalesce(p_terrain,'')) not in ('plain','hilly') then raise exception 'Terrain must be plain or hilly'; end if;
 return query
 select v.id,dp.user_id,v.category,
  round((6371*2*asin(sqrt(power(sin(radians(p.latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(p.latitude))*power(sin(radians(p.longitude-p_pickup_longitude)/2),2))))::numeric,2),
  case when lower(p_terrain)='hilly' then v.hill_rate_per_km else v.plain_rate_per_km end,
  lower(p_terrain),p.updated_at
 from public.driver_live_presence p join public.driver_profiles dp on dp.user_id=p.driver_id join public.vehicles v on v.driver_id=dp.user_id
 where dp.verification_status='approved' and dp.online=true and v.active=true and v.verification_status='approved'
  and lower(v.category)=lower(trim(p_vehicle_category))
  and case when lower(p_terrain)='hilly' then v.hill_rate_per_km else v.plain_rate_per_km end is not null
  and p.updated_at>now()-interval '2 minutes'
 order by (6371*2*asin(sqrt(power(sin(radians(p.latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(p.latitude))*power(sin(radians(p.longitude-p_pickup_longitude)/2),2)))) asc limit 10;
end; $$;
revoke all on function public.driver_upsert_prebooking_presence(double precision,double precision,double precision) from public,anon;
grant execute on function public.driver_upsert_prebooking_presence(double precision,double precision,double precision) to authenticated;
revoke all on function public.driver_clear_prebooking_presence() from public,anon;
grant execute on function public.driver_clear_prebooking_presence() to authenticated;
revoke all on function public.customer_find_nearest_taxi_drivers(double precision,double precision,text,text) from public,anon;
grant execute on function public.customer_find_nearest_taxi_drivers(double precision,double precision,text,text) to authenticated;

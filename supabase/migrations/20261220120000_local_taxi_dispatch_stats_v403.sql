-- v403: private Driver and Admin statistics for Local Taxi dispatch attempts.
-- Accepted offer counts are also the deterministic tie-breaker after GPS distance.
create index if not exists taxi_local_dispatch_attempts_driver_response_idx
  on public.taxi_local_dispatch_attempts(driver_id,response);

create or replace function public.driver_get_my_local_taxi_dispatch_stats()
returns table(accepted_rides bigint,passed_offers bigint,timed_out_offers bigint,total_offers bigint)
language plpgsql
stable
security definer
set search_path=public,pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.driver_profiles dp where dp.user_id=auth.uid()) then
    raise exception 'Driver profile required';
  end if;
  return query
  select
    count(*) filter(where a.response='accepted'),
    count(*) filter(where a.response='passed'),
    count(*) filter(where a.response='timed_out'),
    count(*) filter(where a.response in ('offered','passed','timed_out','accepted'))
  from public.taxi_local_dispatch_attempts a
  where a.driver_id=auth.uid();
end;
$$;

create or replace function public.admin_list_local_taxi_dispatch_stats()
returns table(driver_id uuid,driver_name text,driver_phone text,accepted_rides bigint,passed_offers bigint,timed_out_offers bigint,total_offers bigint)
language plpgsql
stable
security definer
set search_path=public,private,pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('reports') then
    raise exception 'Reports permission required';
  end if;
  return query
  select dp.user_id,coalesce(p.full_name,'—'),coalesce(p.phone,'—'),
    count(a.id) filter(where a.response='accepted'),
    count(a.id) filter(where a.response='passed'),
    count(a.id) filter(where a.response='timed_out'),
    count(a.id) filter(where a.response in ('offered','passed','timed_out','accepted'))
  from public.driver_profiles dp
  left join public.profiles p on p.id=dp.user_id
  left join public.taxi_local_dispatch_attempts a on a.driver_id=dp.user_id
  group by dp.user_id,p.full_name,p.phone
  order by count(a.id) filter(where a.response='accepted') desc,
           count(a.id) desc,coalesce(p.full_name,'') asc;
end;
$$;

revoke all on function public.driver_get_my_local_taxi_dispatch_stats() from public,anon;
grant execute on function public.driver_get_my_local_taxi_dispatch_stats() to authenticated;
revoke all on function public.admin_list_local_taxi_dispatch_stats() from public,anon;
grant execute on function public.admin_list_local_taxi_dispatch_stats() to authenticated;

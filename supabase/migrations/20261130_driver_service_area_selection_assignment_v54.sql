create or replace function public.driver_list_available_service_areas()
returns table(id uuid, district text, locality text, local_auto_enabled boolean, area_type text)
language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  return query select a.id,a.district,a.locality,a.local_auto_enabled,a.area_type
    from public.service_areas a where a.active=true order by a.district,a.locality;
end;
$function$;

create or replace function public.driver_set_my_service_areas(p_area_ids uuid[])
returns uuid[] language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_user_id uuid := auth.uid(); v_count integer;
begin
  if v_user_id is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.driver_profiles d where d.user_id=v_user_id) then
    raise exception 'पहले Driver Registration पूरा करें।';
  end if;
  if p_area_ids is null then p_area_ids := array[]::uuid[]; end if;
  select count(distinct x) into v_count from unnest(p_area_ids) x;
  if v_count <> cardinality(p_area_ids) then raise exception 'एक ही क्षेत्र दो बार चुना गया है।'; end if;
  if exists(select 1 from unnest(p_area_ids) x left join public.service_areas a on a.id=x and a.active=true where a.id is null) then
    raise exception 'चुना गया कोई क्षेत्र उपलब्ध नहीं है।';
  end if;
  update public.driver_profiles set service_areas=p_area_ids, online=false where user_id=v_user_id;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(v_user_id,'driver_service_areas_updated','driver',v_user_id,jsonb_build_object('area_ids',p_area_ids));
  return p_area_ids;
end;
$function$;

create or replace function public.admin_assign_driver_service_areas(p_driver_id uuid,p_area_ids uuid[])
returns uuid[] language plpgsql security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_count integer;
begin
  if auth.uid() is null or not private.admin_has_permission('service_area_management') then
    raise exception 'Service area management permission required';
  end if;
  if p_driver_id is null or not exists(select 1 from public.driver_profiles where user_id=p_driver_id) then
    raise exception 'Driver profile not found';
  end if;
  if p_area_ids is null then p_area_ids := array[]::uuid[]; end if;
  select count(distinct x) into v_count from unnest(p_area_ids) x;
  if v_count <> cardinality(p_area_ids) then raise exception 'Duplicate service area IDs'; end if;
  if exists(select 1 from unnest(p_area_ids) x left join public.service_areas a on a.id=x and a.active=true where a.id is null) then
    raise exception 'One or more selected service areas are inactive or missing';
  end if;
  update public.driver_profiles set service_areas=p_area_ids, online=false where user_id=p_driver_id;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'admin_assigned_driver_service_areas','driver',p_driver_id,jsonb_build_object('area_ids',p_area_ids));
  return p_area_ids;
end;
$function$;

revoke all on function public.driver_list_available_service_areas() from public,anon;
grant execute on function public.driver_list_available_service_areas() to authenticated;
revoke all on function public.driver_set_my_service_areas(uuid[]) from public,anon;
grant execute on function public.driver_set_my_service_areas(uuid[]) to authenticated;
revoke all on function public.admin_assign_driver_service_areas(uuid,uuid[]) from public,anon;
grant execute on function public.admin_assign_driver_service_areas(uuid,uuid[]) to authenticated;

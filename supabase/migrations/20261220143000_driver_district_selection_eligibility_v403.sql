-- v403: Driver district selection replaces Driver locality/service-area selection for Local Taxi and Sharing.
-- Admin-managed active service areas remain the authoritative operational/terrain boundary.
-- Branch-only migration. Do not apply to production without explicit approval.

alter table public.driver_profiles
  add column if not exists selected_districts text[] not null default array[]::text[];

create index if not exists driver_profiles_selected_districts_gin
  on public.driver_profiles using gin (selected_districts);

create or replace function public.driver_list_available_districts()
returns table(district text, active_area_count bigint)
language plpgsql stable security definer
set search_path=public,private,pg_temp
as $function$
declare v_user uuid:=auth.uid();
begin
  if v_user is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.driver_profiles where user_id=v_user) then
    raise exception 'पहले Driver Registration पूरा करें।';
  end if;
  return query
  select sa.district,count(*)::bigint
  from public.service_areas sa
  join public.driver_profiles dp on dp.user_id=v_user
  where sa.active=true
    and (cardinality(coalesce(dp.admin_service_areas,array[]::uuid[]))=0
      or sa.id=any(dp.admin_service_areas))
  group by sa.district
  order by sa.district;
end;
$function$;

create or replace function public.driver_set_my_districts(p_districts text[])
returns text[]
language plpgsql security definer
set search_path=public,private,pg_temp
as $function$
declare
  v_user uuid:=auth.uid();
  v_requested text[];
  v_count integer;
begin
  if v_user is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.driver_profiles where user_id=v_user) then
    raise exception 'पहले Driver Registration पूरा करें।';
  end if;
  select coalesce(array_agg(distinct trim(x) order by trim(x)),array[]::text[])
    into v_requested
  from unnest(coalesce(p_districts,array[]::text[])) x
  where nullif(trim(x),'') is not null;
  select count(distinct lower(trim(x))) into v_count from unnest(coalesce(p_districts,array[]::text[])) x
    where nullif(trim(x),'') is not null;
  if cardinality(v_requested)<>v_count then
    raise exception 'जिलों की सूची में duplicate चयन है।';
  end if;
  if exists(
    select 1 from unnest(v_requested) requested(district)
    where not exists(
      select 1 from public.service_areas sa
      join public.driver_profiles dp on dp.user_id=v_user
      where sa.active=true and lower(trim(sa.district))=lower(trim(requested.district))
        and (cardinality(coalesce(dp.admin_service_areas,array[]::uuid[]))=0
          or sa.id=any(dp.admin_service_areas))
    )
  ) then
    raise exception 'चुना गया जिला Admin की Active/Authorized District सूची में उपलब्ध नहीं है।';
  end if;
  update public.driver_profiles
    set selected_districts=v_requested,online=false
    where user_id=v_user;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(v_user,'driver_selected_districts_updated','driver',v_user,
    jsonb_build_object('districts',v_requested));
  return v_requested;
end;
$function$;

create or replace function public.driver_is_eligible_for_district(p_driver_id uuid,p_district text)
returns boolean
language sql stable security definer
set search_path=public,pg_temp
as $function$
  select exists(
    select 1
    from public.driver_profiles dp
    where dp.user_id=p_driver_id
      and nullif(trim(p_district),'') is not null
      and exists(
        select 1 from unnest(coalesce(dp.selected_districts,array[]::text[])) selected(district)
        where lower(trim(selected.district))=lower(trim(p_district))
      )
      and exists(
        select 1 from public.service_areas sa
        where sa.active=true and lower(trim(sa.district))=lower(trim(p_district))
          and (cardinality(coalesce(dp.admin_service_areas,array[]::uuid[]))=0
            or sa.id=any(dp.admin_service_areas))
      )
  );
$function$;

create or replace function public.driver_set_online(p_online boolean)
returns boolean
language plpgsql security definer
set search_path=public,private,pg_temp
as $function$
declare v_user uuid:=auth.uid();
begin
  if v_user is null then raise exception 'Login required'; end if;
  if not exists(select 1 from public.driver_profiles where user_id=v_user and verification_status='approved') then
    raise exception 'Driver approval is required before going online';
  end if;
  if coalesce(p_online,false) then
    if not exists(select 1 from public.vehicles where driver_id=v_user and active=true and verification_status='approved') then
      raise exception 'At least one active approved vehicle is required';
    end if;
    if not exists(select 1 from public.driver_profiles dp
      where dp.user_id=v_user and cardinality(coalesce(dp.selected_districts,array[]::text[]))>0) then
      raise exception 'Online होने से पहले कम-से-कम एक District चुनकर Save करें।';
    end if;
    if exists(
      select 1 from public.driver_profiles dp
      cross join lateral unnest(coalesce(dp.selected_districts,array[]::text[])) chosen(district)
      where dp.user_id=v_user and not public.driver_is_eligible_for_district(v_user,chosen.district)
    ) then
      raise exception 'आपके चुने हुए जिलों में कोई जिला Admin की Active/Authorized सूची में नहीं है। Districts दोबारा Save करें।';
    end if;
  else
    delete from public.driver_live_presence where driver_id=v_user;
  end if;
  update public.driver_profiles set online=coalesce(p_online,false) where user_id=v_user;
  return true;
end;
$function$;

-- Enforce selected-district eligibility at every Local Taxi dispatch candidate scan.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) into v_def;
  v_old := 'and p.district is not null';
  v_new := 'and p.district is not null and public.driver_is_eligible_for_district(dp.user_id,p.district) and public.driver_is_eligible_for_district(dp.user_id,v_session.pickup_district)';
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Local Taxi dispatch district filter anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  select pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) into v_def;
  v_old := 'and p.district is not null';
  v_new := 'and p.district is not null and public.driver_is_eligible_for_district(dp.user_id,p.district) and public.driver_is_eligible_for_district(dp.user_id,v_district)';
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Local Taxi booking-start district filter anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Re-check selected district at acceptance; do not weaken the active 30-second offer guard.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) into v_def;
  v_old := $old$    IF v_booking_type='local' THEN
      PERFORM 1 FROM public.taxi_local_dispatch_sessions d
$old$;
  v_new := $new$    IF v_booking_type='local' THEN
      IF NOT EXISTS (
        SELECT 1 FROM public.driver_live_presence p
        WHERE p.driver_id=v_driver_id AND p.updated_at>now()-interval '2 minutes'
          AND p.district IS NOT NULL
          AND public.driver_is_eligible_for_district(v_driver_id,p.district)
      ) THEN
        RAISE EXCEPTION 'Local Taxi स्वीकार करने से पहले आपका वर्तमान GPS जिला सत्यापित होना चाहिए और आपके चुने हुए जिलों में होना चाहिए।';
      END IF;
      IF NOT public.driver_is_eligible_for_district(v_driver_id,v_pickup_district) THEN
        RAISE EXCEPTION 'यह Local Taxi Ride आपके चुने हुए जिलों में नहीं आती।';
      END IF;
      PERFORM 1 FROM public.taxi_local_dispatch_sessions d
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Local Taxi acceptance anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Sharing pickup still must resolve to an Admin-active service area (for terrain/fare policy),
-- but the Driver no longer has to preselect individual localities. District selection controls eligibility.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) into v_def;
  v_old := $old$ IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true
   AND cardinality(COALESCE(d.service_areas,ARRAY[]::uuid[]))>0
   AND (cardinality(COALESCE(d.admin_service_areas,ARRAY[]::uuid[]))=0 OR COALESCE(d.service_areas,ARRAY[]::uuid[]) <@ d.admin_service_areas)) THEN
  RAISE EXCEPTION 'Only approved online drivers with saved Admin-authorized service areas can publish sharing trips';
 END IF;
 SELECT sa.* INTO v_area
 FROM public.service_areas sa
 JOIN public.driver_profiles dp ON dp.user_id=auth.uid()
 WHERE sa.id=p_pickup_service_area_id AND sa.active=true
  AND sa.id=ANY(COALESCE(dp.service_areas,ARRAY[]::uuid[]))
  AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR sa.id=ANY(dp.admin_service_areas));
$old$;
  v_new := $new$ IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true
   AND public.driver_is_eligible_for_district(d.user_id,(SELECT sa.district FROM public.service_areas sa WHERE sa.id=p_pickup_service_area_id AND sa.active=true))) THEN
  RAISE EXCEPTION 'केवल Approved/Online Driver अपने चुने हुए District में Sharing Trip प्रकाशित कर सकता है।';
 END IF;
 SELECT sa.* INTO v_area
 FROM public.service_areas sa
 JOIN public.driver_profiles dp ON dp.user_id=auth.uid()
 WHERE sa.id=p_pickup_service_area_id AND sa.active=true
  AND lower(trim(sa.district))=ANY(ARRAY(SELECT lower(trim(x)) FROM unnest(COALESCE(dp.selected_districts,ARRAY[]::text[])) x))
  AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR sa.id=ANY(dp.admin_service_areas));
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Sharing trip district authorization anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Approval may be completed before district selection; going Online is blocked until districts are saved.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.admin_set_driver_status(uuid,text,text)'::regprocedure) into v_def;
  v_old := $old$  IF p_status='approved' THEN
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0) THEN
    v_missing:=array_append(v_missing,'driver_selected_service_area');
  END IF;
  IF EXISTS(
    SELECT 1 FROM public.driver_profiles dp
    CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) x(area_id)
    LEFT JOIN public.service_areas sa ON sa.id=x.area_id AND sa.active=true
    WHERE dp.user_id=p_driver_id AND sa.id IS NULL
  ) THEN v_missing:=array_append(v_missing,'active_service_area'); END IF;
  IF EXISTS(
    SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id
      AND cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))>0
      AND NOT (COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
  ) THEN v_missing:=array_append(v_missing,'admin_service_area_limit'); END IF;
$old$;
  v_new := $new$  IF p_status='approved' THEN
  -- District selection is completed by the Driver before going Online, not an Admin approval prerequisite.
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Admin approval service-area requirement anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Repoint the Admin taxi-readiness count from obsolete Driver-selected localities to saved districts.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.admin_get_taxi_setup_readiness()'::regprocedure) into v_def;
  v_old := $old$      'approved_without_area', (SELECT count(*) FROM public.driver_profiles
        WHERE verification_status='approved'
          AND cardinality(CASE WHEN cardinality(admin_service_areas)>0 THEN admin_service_areas ELSE service_areas END)=0)
$old$;
  v_new := $new$      'approved_without_area', (SELECT count(*) FROM public.driver_profiles
        WHERE verification_status='approved'
          AND cardinality(COALESCE(selected_districts,ARRAY[]::text[]))=0)
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Taxi readiness selected-district metric anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Expose the Driver's saved district selection in the Admin approval checklist.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.admin_get_driver_approval_checklist(uuid)'::regprocedure) into v_def;
  v_old := $old$  'assigned_service_areas',cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])),
  'admin_assigned_service_areas',cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))
$old$;
  v_new := $new$  'selected_districts',COALESCE(dp.selected_districts,ARRAY[]::text[]),
  'selected_district_count',cardinality(COALESCE(dp.selected_districts,ARRAY[]::text[])),
  'assigned_service_areas',cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])),
  'admin_assigned_service_areas',cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'v403 safety stop: Admin driver checklist district field anchor not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

revoke all on function public.driver_list_available_districts() from public,anon;
grant execute on function public.driver_list_available_districts() to authenticated;
revoke all on function public.driver_set_my_districts(text[]) from public,anon;
grant execute on function public.driver_set_my_districts(text[]) to authenticated;
revoke all on function public.driver_is_eligible_for_district(uuid,text) from public,anon,authenticated;
revoke all on function public.driver_set_online(boolean) from public,anon;
grant execute on function public.driver_set_online(boolean) to authenticated;

notify pgrst,'reload schema';

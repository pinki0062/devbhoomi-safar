-- Global partner subscription fee switch.
-- Default is OFF: initial Driver / Hotel Owner registration is free.
-- Existing per-driver exemptions are preserved when the global switch is toggled.

begin;

alter table public.partner_security_settings
  add column if not exists subscription_fee_enabled boolean not null default false;

alter table public.driver_subscriptions
  add column if not exists global_fee_exempted boolean not null default false,
  add column if not exists global_fee_previous_exempt boolean not null default false;

create or replace function public.get_partner_subscription_fee_enabled()
returns boolean
language plpgsql
stable
security definer
set search_path=public,pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  return coalesce((select s.subscription_fee_enabled
                   from public.partner_security_settings s
                   where s.id=true),false);
end;
$$;

create or replace function public.admin_set_partner_subscription_fee_enabled(p_enabled boolean)
returns boolean
language plpgsql
security definer
set search_path=public,private,pg_temp
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts aa
    where aa.user_id=auth.uid() and aa.active=true and aa.admin_level='owner'
  ) then
    raise exception 'केवल सक्रिय Owner Admin Subscription Fee ON/OFF कर सकता है।';
  end if;

  insert into public.partner_security_settings(
    id,enabled,driver_amount,hotel_owner_amount,vehicle_owner_amount,
    subscription_fee_enabled,updated_by,updated_at
  )
  values(true,false,0,0,0,coalesce(p_enabled,false),auth.uid(),now())
  on conflict(id) do update
    set subscription_fee_enabled=excluded.subscription_fee_enabled,
        updated_by=auth.uid(),
        updated_at=now();

  if coalesce(p_enabled,false)=false then
    update public.driver_subscriptions
       set global_fee_previous_exempt=case
             when global_fee_exempted then global_fee_previous_exempt
             else exempt_by_admin
           end,
           global_fee_exempted=true,
           exempt_by_admin=true,
           updated_at=now();

    insert into public.driver_subscriptions(
      driver_id,status,exempt_by_admin,global_fee_exempted,global_fee_previous_exempt
    )
    select dp.user_id,'inactive',true,true,false
      from public.driver_profiles dp
     where dp.verification_status='approved'
    on conflict(driver_id) do update
      set global_fee_previous_exempt=case
            when public.driver_subscriptions.global_fee_exempted
              then public.driver_subscriptions.global_fee_previous_exempt
            else public.driver_subscriptions.exempt_by_admin
          end,
          global_fee_exempted=true,
          exempt_by_admin=true,
          updated_at=now();
  else
    update public.driver_subscriptions
       set exempt_by_admin=case
             when global_fee_exempted then global_fee_previous_exempt
             else exempt_by_admin
           end,
           global_fee_exempted=false,
           global_fee_previous_exempt=false,
           updated_at=now()
     where global_fee_exempted=true;
  end if;

  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'partner_subscription_fee_setting_updated','partner_subscription_settings',null,
    jsonb_build_object('subscription_fee_enabled',coalesce(p_enabled,false),
                       'driver_global_exemptions_applied',coalesce(p_enabled,false)=false));

  return coalesce(p_enabled,false);
end;
$$;

-- Apply the initial OFF default to every already-approved Driver.
update public.driver_subscriptions
   set global_fee_previous_exempt=case
         when global_fee_exempted then global_fee_previous_exempt
         else exempt_by_admin
       end,
       global_fee_exempted=true,
       exempt_by_admin=true,
       updated_at=now();

insert into public.driver_subscriptions(
  driver_id,status,exempt_by_admin,global_fee_exempted,global_fee_previous_exempt
)
select dp.user_id,'inactive',true,true,false
  from public.driver_profiles dp
 where dp.verification_status='approved'
on conflict(driver_id) do update
  set global_fee_previous_exempt=case
        when public.driver_subscriptions.global_fee_exempted
          then public.driver_subscriptions.global_fee_previous_exempt
        else public.driver_subscriptions.exempt_by_admin
      end,
      global_fee_exempted=true,
      exempt_by_admin=true,
      updated_at=now();

-- When the fee is OFF, newly approved Drivers receive a recorded global exemption.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.admin_set_driver_status(uuid,text,text)'::regprocedure) into v_def;
  v_old := $old$
 UPDATE public.vehicles
 SET active=(p_status='approved' AND verification_status='approved')
 WHERE driver_id=p_driver_id;

 INSERT INTO public.audit_logs
$old$;
  v_new := $new$
 UPDATE public.vehicles
 SET active=(p_status='approved' AND verification_status='approved')
 WHERE driver_id=p_driver_id;

 IF p_status='approved' AND NOT public.get_partner_subscription_fee_enabled() THEN
   INSERT INTO public.driver_subscriptions(
     driver_id,status,exempt_by_admin,global_fee_exempted,global_fee_previous_exempt
   ) VALUES(p_driver_id,'inactive',true,true,false)
   ON CONFLICT(driver_id) DO UPDATE
     SET global_fee_previous_exempt=CASE
           WHEN public.driver_subscriptions.global_fee_exempted
             THEN public.driver_subscriptions.global_fee_previous_exempt
           ELSE public.driver_subscriptions.exempt_by_admin
         END,
         global_fee_exempted=true,
         exempt_by_admin=true,
         updated_at=now();
 END IF;

 INSERT INTO public.audit_logs
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Expected Driver approval block not found; subscription fee migration stopped safely';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Do not create payment requests or time-limited trials while the fee switch is OFF.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.driver_request_subscription(text)'::regprocedure) into v_def;
  v_old := $old$BEGIN
$old$;
  v_new := $new$BEGIN
  IF NOT public.get_partner_subscription_fee_enabled() THEN
    RAISE EXCEPTION 'Subscription Fee अभी OFF है। Driver से कोई payment आवश्यक नहीं है।';
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Driver subscription request entry point not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  select pg_get_functiondef('public.admin_start_driver_subscription_trial(uuid)'::regprocedure) into v_def;
  v_old := $old$BEGIN
$old$;
  v_new := $new$BEGIN
  IF NOT public.get_partner_subscription_fee_enabled() THEN
    RAISE EXCEPTION 'Subscription Fee OFF है; Driver को global free exemption दिया गया है।';
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Admin Driver trial entry point not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$$;

-- Partner-wide subscription checks must also respect the same global OFF switch.
create or replace function public.partner_subscription_is_valid(p_partner_user_id uuid,p_partner_type text)
returns boolean
language sql
stable
security definer
set search_path=public,pg_temp
as $
  select not public.get_partner_subscription_fee_enabled()
    or exists (
      select 1 from public.partner_subscriptions ps
       where ps.partner_user_id=p_partner_user_id
         and ps.partner_type=p_partner_type
         and (ps.exempt_by_admin
           or (ps.status='trialing' and ps.trial_ends_at>now())
           or (ps.status='active' and ps.current_period_end>now()))
    );
$;

do $
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.admin_start_partner_subscription_trial(uuid,text)'::regprocedure) into v_def;
  v_old := $old$BEGIN
$old$;
  v_new := $new$BEGIN
  IF NOT public.get_partner_subscription_fee_enabled() THEN
    RAISE EXCEPTION 'Subscription Fee OFF है; Partner से कोई payment आवश्यक नहीं है।';
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Partner subscription trial entry point not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  select pg_get_functiondef('public.admin_activate_partner_subscription(uuid,text,text,text)'::regprocedure) into v_def;
  v_old := $old$BEGIN
$old$;
  v_new := $new$BEGIN
  IF NOT public.get_partner_subscription_fee_enabled() THEN
    RAISE EXCEPTION 'Subscription Fee OFF है; Partner activation या renewal payment की आवश्यकता नहीं है।';
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Partner subscription activation entry point not found';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end;
$;

revoke all on function public.get_partner_subscription_fee_enabled() from public,anon;
grant execute on function public.get_partner_subscription_fee_enabled() to authenticated;
revoke all on function public.admin_set_partner_subscription_fee_enabled(boolean) from public,anon;
grant execute on function public.admin_set_partner_subscription_fee_enabled(boolean) to authenticated;

commit;

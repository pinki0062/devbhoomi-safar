-- Devbhoomi Safar: Customer Account Management migration preflight.
-- READ-ONLY: this script performs catalog/data SELECTs only. It does not
-- insert/update/delete records, create objects, or apply migrations.
-- Run only after the migration has been applied to an isolated test database.
-- On the current empty Staging project, this is expected to stop at prerequisite checks.

do $preflight$
declare
  v_table text;
  v_trigger text;
  v_missing text[] := array[]::text[];
  v_required_tables text[] := array[
    'profiles','user_roles','admin_accounts','audit_logs','bookings',
    'shared_taxi_bookings','parcel_bookings','hotel_booking_groups',
    'hotel_bookings','tour_bookings','char_dham_bookings',
    'platform_service_settings'
  ];
  v_required_triggers text[] := array[
    'bookings_require_active_customer',
    'shared_taxi_bookings_require_active_customer',
    'parcel_bookings_require_active_customer',
    'hotel_booking_groups_require_active_customer',
    'hotel_bookings_require_active_customer',
    'tour_bookings_require_active_customer',
    'char_dham_bookings_require_active_customer'
  ];
  v_required_services text[] := array[
    'local_taxi','outstation_taxi','sharing_taxi','hotel','parcel','tour_packages'
  ];
  v_def text;
begin
  -- Base schema prerequisites.
  foreach v_table in array v_required_tables loop
    if to_regclass('public.' || v_table) is null then
      v_missing := array_append(v_missing, 'missing table public.' || v_table);
    end if;
  end loop;

  if cardinality(v_missing) > 0 then
    raise exception 'BASE_SCHEMA_FAILED: %', array_to_string(v_missing, '; ');
  end if;

  -- Required columns used by the migration and customer list query.
  if not exists (
    select 1 from information_schema.columns
    where table_schema='public' and table_name='profiles' and column_name='account_status'
  ) then
    raise exception 'SCHEMA_FAILED: profiles.account_status is missing';
  end if;
  foreach v_table in array array[
    'bookings','shared_taxi_bookings','parcel_bookings','hotel_booking_groups',
    'hotel_bookings','tour_bookings','char_dham_bookings'
  ] loop
    if not exists (
      select 1 from information_schema.columns
      where table_schema='public' and table_name=v_table and column_name='customer_id'
    ) then
      raise exception 'SCHEMA_FAILED: public.%.customer_id is missing', v_table;
    end if;
  end loop;

  -- Role and account status constraints must support the migration values.
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.user_roles'::regclass
      and conname='user_roles_role_check'
      and pg_get_constraintdef(oid) like '%customer%'
  ) then
    raise exception 'ROLE_FAILED: user_roles constraint does not allow customer';
  end if;
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.profiles'::regclass
      and conname='profiles_account_status_check'
      and pg_get_constraintdef(oid) like '%blocked%'
      and pg_get_constraintdef(oid) like '%suspended%'
  ) then
    raise exception 'STATUS_FAILED: profile status constraint does not allow blocked/suspended';
  end if;

  -- Existing service keys required by the customer booking guard.
  select array_agg(x) into v_missing
  from unnest(v_required_services) x
  where not exists (
    select 1 from public.platform_service_settings ps where ps.service_key=x
  );
  if coalesce(cardinality(v_missing),0) > 0 then
    raise exception 'SERVICE_KEYS_FAILED: missing %', array_to_string(v_missing, ', ');
  end if;

  -- Functions and privilege boundaries installed by the migration.
  if to_regprocedure('public.ensure_my_customer_role()') is null
     or to_regprocedure('public.admin_list_customer_profiles(text,integer)') is null
     or to_regprocedure('public.admin_set_customer_account_status(uuid,text)') is null
     or to_regprocedure('private.guard_active_customer_booking()') is null
     or to_regprocedure('private.guard_profile_account_status_change()') is null then
    raise exception 'FUNCTION_FAILED: one or more Customer Account functions are missing';
  end if;

  if not has_function_privilege('authenticated',
       'public.ensure_my_customer_role()', 'EXECUTE')
     or not has_function_privilege('authenticated',
       'public.admin_list_customer_profiles(text,integer)', 'EXECUTE')
     or not has_function_privilege('authenticated',
       'public.admin_set_customer_account_status(uuid,text)', 'EXECUTE') then
    raise exception 'GRANT_FAILED: authenticated execution grant missing';
  end if;
  if has_function_privilege('anon',
       'public.ensure_my_customer_role()', 'EXECUTE')
     or has_function_privilege('anon',
       'public.admin_list_customer_profiles(text,integer)', 'EXECUTE')
     or has_function_privilege('anon',
       'public.admin_set_customer_account_status(uuid,text)', 'EXECUTE') then
    raise exception 'SECURITY_FAILED: anon has an unexpected function grant';
  end if;

  -- Every booking table must have its active-customer guard trigger.
  foreach v_trigger in array v_required_triggers loop
    if not exists (
      select 1 from pg_trigger t
      join pg_class c on c.oid=t.tgrelid
      join pg_namespace n on n.oid=c.relnamespace
      where n.nspname='public' and not t.tgisinternal and t.tgname=v_trigger
    ) then
      v_missing := array_append(v_missing, v_trigger);
    end if;
  end loop;
  if coalesce(cardinality(v_missing),0) > 0 then
    raise exception 'TRIGGER_FAILED: missing customer guard triggers: %',
      array_to_string(v_missing, ', ');
  end if;

  -- Ensure the installed booking guard includes legacy and current taxi aliases.
  select pg_get_functiondef(to_regprocedure('private.guard_active_customer_booking()'))
    into v_def;
  if position('when ''local'' then ''local_taxi''' in v_def)=0
     or position('when ''outstation_personal'' then ''outstation_taxi''' in v_def)=0
     or position('when ''personal'' then ''outstation_taxi''' in v_def)=0
     or position('when ''outstation'' then ''outstation_taxi''' in v_def)=0
     or position('when ''outstation_sharing'' then ''sharing_taxi''' in v_def)=0 then
    raise exception 'BOOKING_ALIAS_FAILED: installed guard is missing a supported booking type mapping';
  end if;

  raise notice 'PASS: Customer Account schema, role/status constraints, service keys, function grants, seven booking triggers and taxi aliases verified.';
end
$preflight$;

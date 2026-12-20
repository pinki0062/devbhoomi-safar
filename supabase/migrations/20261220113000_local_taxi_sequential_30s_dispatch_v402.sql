-- v402: Sequential 30-second Local Taxi offers, ordered by verified GPS distance then accepted-ride count.
-- Branch-only migration. Do not apply to production without explicit approval.

create table if not exists public.taxi_local_dispatch_sessions (
  booking_id uuid primary key references public.bookings(id) on delete cascade,
  pickup_district text not null,
  candidate_driver_ids uuid[] not null default array[]::uuid[],
  current_index integer not null default 0,
  current_driver_id uuid,
  offer_started_at timestamptz,
  offer_expires_at timestamptz,
  status text not null default 'queued'
    check (status in ('queued','offering','accepted','no_drivers','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.taxi_local_dispatch_attempts (
  id bigint generated always as identity primary key,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  driver_id uuid not null references public.driver_profiles(user_id) on delete cascade,
  offer_started_at timestamptz not null default now(),
  offer_expires_at timestamptz not null,
  response text not null default 'offered'
    check (response in ('offered','passed','timed_out','accepted','skipped')),
  responded_at timestamptz
);
create index if not exists taxi_local_dispatch_attempts_booking_idx
  on public.taxi_local_dispatch_attempts(booking_id, id);
create index if not exists taxi_local_dispatch_sessions_expiry_idx
  on public.taxi_local_dispatch_sessions(offer_expires_at)
  where status='offering';
-- Database-enforced guard: a Driver can never hold two active Local Taxi offers.
create unique index if not exists taxi_local_dispatch_one_active_offer_per_driver_idx
  on public.taxi_local_dispatch_sessions(current_driver_id)
  where status='offering' and current_driver_id is not null;
alter table public.taxi_local_dispatch_sessions enable row level security;
alter table public.taxi_local_dispatch_attempts enable row level security;
revoke all on public.taxi_local_dispatch_sessions from anon, authenticated;
revoke all on public.taxi_local_dispatch_attempts from anon, authenticated;

create or replace function public.driver_advance_local_taxi_dispatch(p_booking_id uuid)
returns text
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_session public.taxi_local_dispatch_sessions%rowtype;
  v_booking public.bookings%rowtype;
  v_driver uuid;
  v_vehicle_ok boolean;
  v_subscription_ok boolean;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_booking_id::text, 1));
  -- Always lock the booking before its dispatch session; accept/pass/timeout share this order.
  select * into v_booking from public.bookings where id=p_booking_id for update;
  select * into v_session
  from public.taxi_local_dispatch_sessions
  where booking_id=p_booking_id
  for update;
  if not found then return 'missing'; end if;
  if v_session.status='accepted' or v_session.status='cancelled' then return v_session.status; end if;

  if v_booking.id is null or v_booking.status <> 'pending' or v_booking.driver_id is not null
     or v_booking.scheduled_at < now()-interval '5 minutes' then
    update public.taxi_local_dispatch_sessions
       set status='cancelled',current_driver_id=null,offer_expires_at=null,updated_at=now()
     where booking_id=p_booking_id;
    return 'cancelled';
  end if;
  if v_session.current_driver_id is not null and v_session.offer_expires_at > now() then
    return 'offering';
  end if;

  if v_session.current_driver_id is not null then
    update public.taxi_local_dispatch_attempts
       set response='timed_out',responded_at=now()
     where booking_id=p_booking_id and driver_id=v_session.current_driver_id
       and response='offered';
    update public.taxi_local_dispatch_sessions
       set current_index=current_index+1,current_driver_id=null,
           offer_started_at=null,offer_expires_at=null,updated_at=now()
     where booking_id=p_booking_id
     returning * into v_session;
  end if;

  loop
    v_driver := v_session.candidate_driver_ids[v_session.current_index+1];
    if v_driver is null then
      -- The original queue is exhausted. Re-scan the whole state for newly eligible
      -- Drivers, but never re-offer this booking to a Driver already attempted.
      select coalesce(array_agg(x.driver_id order by x.distance_km asc,x.accepted_count desc,x.driver_id),array[]::uuid[])
        into v_session.candidate_driver_ids
      from (
        select distinct on (dp.user_id)
          dp.user_id as driver_id,
          (6371*2*asin(sqrt(
            power(sin(radians(p.latitude-v_booking.pickup_latitude)/2),2)
            + cos(radians(v_booking.pickup_latitude))*cos(radians(p.latitude))
            * power(sin(radians(p.longitude-v_booking.pickup_longitude)/2),2)
          ))) as distance_km,
          coalesce((select count(*) from public.taxi_local_dispatch_attempts accepted
            where accepted.driver_id=dp.user_id and accepted.response='accepted'),0)::bigint as accepted_count
        from public.driver_profiles dp
        join public.driver_live_presence p on p.driver_id=dp.user_id
        join public.vehicles v on v.driver_id=dp.user_id
        where dp.verification_status='approved' and dp.online=true
          and p.updated_at>now()-interval '2 minutes' and p.district is not null
          and p.latitude between -90 and 90 and p.longitude between -180 and 180
          and v.active=true and v.verification_status='approved'
          and lower(v.category)=lower(v_booking.vehicle_category)
          and not exists (
            select 1 from public.taxi_local_dispatch_attempts tried
            where tried.booking_id=p_booking_id and tried.driver_id=dp.user_id
          )
          and not exists (
            select 1 from public.taxi_local_dispatch_sessions other_offer
            where other_offer.booking_id<>p_booking_id
              and other_offer.current_driver_id=dp.user_id
              and other_offer.status='offering' and other_offer.offer_expires_at>now()
          )
          and not exists (
            select 1 from public.bookings busy
            where busy.driver_id=dp.user_id and busy.id<>p_booking_id
              and busy.status in ('accepted','driver_arriving','ongoing')
              and tstzrange(busy.scheduled_at,busy.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(busy.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
                  && tstzrange(v_booking.scheduled_at,v_booking.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(v_booking.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
          )
        order by dp.user_id,
              (6371*2*asin(sqrt(
            power(sin(radians(p.latitude-v_booking.pickup_latitude)/2),2)
            + cos(radians(v_booking.pickup_latitude))*cos(radians(p.latitude))
            * power(sin(radians(p.longitude-v_booking.pickup_longitude)/2),2)
          ))) asc,
          coalesce((select count(*) from public.taxi_local_dispatch_attempts accepted
            where accepted.driver_id=dp.user_id and accepted.response='accepted'),0) desc
      ) x;

      if coalesce(cardinality(v_session.candidate_driver_ids),0)=0 then
        update public.taxi_local_dispatch_sessions
           set status='no_drivers',current_driver_id=null,offer_expires_at=null,updated_at=now()
         where booking_id=p_booking_id;
        return 'no_drivers';
      end if;
      update public.taxi_local_dispatch_sessions
         set candidate_driver_ids=v_session.candidate_driver_ids,
             current_index=0,status='queued',updated_at=now()
       where booking_id=p_booking_id
       returning * into v_session;
      v_driver := v_session.candidate_driver_ids[1];
    end if;

    select exists (
      select 1 from public.driver_profiles dp
      join public.driver_live_presence p on p.driver_id=dp.user_id
      where dp.user_id=v_driver and dp.verification_status='approved' and dp.online=true
        and p.updated_at > now()-interval '2 minutes'
        and p.district is not null
        and not exists (
          select 1 from public.taxi_local_dispatch_sessions other_offer
          where other_offer.booking_id<>p_booking_id
            and other_offer.current_driver_id=v_driver
            and other_offer.status='offering' and other_offer.offer_expires_at>now()
        )
        and not exists (
          select 1 from public.bookings busy
          where busy.driver_id=v_driver and busy.id<>p_booking_id
            and busy.status in ('accepted','driver_arriving','ongoing')
            and tstzrange(busy.scheduled_at,busy.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(busy.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
                && tstzrange(v_booking.scheduled_at,v_booking.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(v_booking.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
        )
    ) into v_vehicle_ok;
    select exists (
      select 1 from public.vehicles v
      where v.driver_id=v_driver and v.active=true and v.verification_status='approved'
        and (v_booking.vehicle_category is null or lower(v.category)=lower(v_booking.vehicle_category))
    ) into v_subscription_ok;
    if v_vehicle_ok and v_subscription_ok then
      begin
        update public.taxi_local_dispatch_sessions
           set current_driver_id=v_driver,offer_started_at=now(),
               offer_expires_at=now()+interval '30 seconds',
               status='offering',updated_at=now()
         where booking_id=p_booking_id;
        insert into public.taxi_local_dispatch_attempts(booking_id,driver_id,offer_expires_at)
        values(p_booking_id,v_driver,now()+interval '30 seconds');
        return 'offering';
      exception when unique_violation then
        -- Another booking won this Driver concurrently; record the skip and advance.
        insert into public.taxi_local_dispatch_attempts(
          booking_id,driver_id,offer_expires_at,response,responded_at
        ) values(p_booking_id,v_driver,now(),'skipped',now());
        -- The common loop tail advances the index exactly once.
      end;
    end if;

    -- Mark a candidate skipped if revalidation failed; this prevents a refresh
    -- from repeatedly cycling the same unavailable Driver.
    insert into public.taxi_local_dispatch_attempts(
      booking_id,driver_id,offer_expires_at,response,responded_at
    )
    select p_booking_id,v_driver,now(),'skipped',now()
    where not exists (
      select 1 from public.taxi_local_dispatch_attempts a
      where a.booking_id=p_booking_id and a.driver_id=v_driver
    );

    update public.taxi_local_dispatch_sessions
       set current_index=current_index+1,updated_at=now()
     where booking_id=p_booking_id
     returning * into v_session;
  end loop;
end;
$$;

create or replace function public.driver_advance_expired_local_taxi_dispatches()
returns integer
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare v_id uuid; v_count integer:=0;
begin
  for v_id in
    select booking_id from public.taxi_local_dispatch_sessions
    where (status='offering' and offer_expires_at<=now())
       or (status='no_drivers' and updated_at<=now()-interval '10 seconds')
    order by coalesce(offer_expires_at,updated_at)
    limit 100
  loop
    perform public.driver_advance_local_taxi_dispatch(v_id);
    v_count:=v_count+1;
  end loop;
  return v_count;
end;
$$;

create or replace function public.start_local_taxi_dispatch_after_booking()
returns trigger
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
  v_district text;
  v_candidates uuid[];
begin
  if new.booking_type <> 'local' or new.status <> 'pending' or new.driver_id is not null then
    return new;
  end if;
  v_district := nullif(trim(new.fare_snapshot->>'district'),'');
  if v_district is null or new.pickup_latitude is null or new.pickup_longitude is null then
    return new;
  end if;

  select coalesce(array_agg(x.driver_id order by x.distance_km asc,x.accepted_count desc,x.driver_id),array[]::uuid[])
    into v_candidates
  from (
    select distinct on (dp.user_id)
      dp.user_id as driver_id,
      (6371*2*asin(sqrt(
        power(sin(radians(p.latitude-new.pickup_latitude)/2),2)
        + cos(radians(new.pickup_latitude))*cos(radians(p.latitude))
        * power(sin(radians(p.longitude-new.pickup_longitude)/2),2)
      ))) as distance_km,
      coalesce((select count(*) from public.taxi_local_dispatch_attempts accepted
        where accepted.driver_id=dp.user_id and accepted.response='accepted'),0)::bigint as accepted_count
    from public.driver_profiles dp
    join public.driver_live_presence p on p.driver_id=dp.user_id
    join public.vehicles v on v.driver_id=dp.user_id
    where dp.verification_status='approved' and dp.online=true
      and p.updated_at>now()-interval '2 minutes'
      and p.district is not null
      and v.active=true and v.verification_status='approved'
      and lower(v.category)=lower(new.vehicle_category)
      and (s.exempt_by_admin=true
        or (s.status='trialing' and s.trial_ends_at>now())
        or (s.status='active' and s.current_period_end>now()))
      and not exists (
        select 1 from public.taxi_local_dispatch_sessions other_offer
        where other_offer.current_driver_id=dp.user_id
          and other_offer.status='offering' and other_offer.offer_expires_at>now()
      )
      and not exists (
        select 1 from public.bookings busy
        where busy.driver_id=dp.user_id and busy.status in ('accepted','driver_arriving','ongoing')
          and tstzrange(busy.scheduled_at,busy.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(busy.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
              && tstzrange(new.scheduled_at,new.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(new.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)),'[)')
      )
    order by dp.user_id,
      (6371*2*asin(sqrt(
        power(sin(radians(p.latitude-new.pickup_latitude)/2),2)
        + cos(radians(new.pickup_latitude))*cos(radians(p.latitude))
        * power(sin(radians(p.longitude-new.pickup_longitude)/2),2)
      ))) asc,
      coalesce((select count(*) from public.taxi_local_dispatch_attempts accepted
        where accepted.driver_id=dp.user_id and accepted.response='accepted'),0) desc
  ) x;

  insert into public.taxi_local_dispatch_sessions(booking_id,pickup_district,candidate_driver_ids)
  values(new.id,v_district,v_candidates)
  on conflict(booking_id) do nothing;
  perform public.driver_advance_local_taxi_dispatch(new.id);
  return new;
end;
$$;

drop trigger if exists trg_start_local_taxi_dispatch on public.bookings;
create trigger trg_start_local_taxi_dispatch
after insert on public.bookings
for each row execute function public.start_local_taxi_dispatch_after_booking();

create or replace function public.driver_pass_taxi_booking(p_booking_id uuid)
returns boolean
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare v_driver uuid:=auth.uid(); v_session public.taxi_local_dispatch_sessions%rowtype;
begin
  if v_driver is null then raise exception 'Login required'; end if;
  -- Match dispatch/timeout lock order to avoid booking/session deadlocks.
  perform pg_advisory_xact_lock(hashtextextended(p_booking_id::text, 1));
  perform 1 from public.bookings where id=p_booking_id and status='pending' and driver_id is null for update;
  if not found then raise exception 'Ride is no longer pending'; end if;
  select * into v_session from public.taxi_local_dispatch_sessions
  where booking_id=p_booking_id for update;
  if not found or v_session.status<>'offering' or v_session.current_driver_id is distinct from v_driver then
    raise exception 'यह Ride Offer अब आपके लिए सक्रिय नहीं है।';
  end if;
  if v_session.offer_expires_at<=now() then
    perform public.driver_advance_local_taxi_dispatch(p_booking_id);
    return false;
  end if;
  update public.taxi_local_dispatch_attempts
     set response='passed',responded_at=now()
   where booking_id=p_booking_id and driver_id=v_driver and response='offered';
  update public.taxi_local_dispatch_sessions
     set offer_expires_at=now(),updated_at=now()
   where booking_id=p_booking_id;
  perform public.driver_advance_local_taxi_dispatch(p_booking_id);
  return true;
end;
$$;

create or replace function public.driver_list_open_taxi_bookings()
returns setof public.bookings
language plpgsql
volatile
security definer
set search_path=public,private,pg_temp
as $$
declare v_driver_id uuid:=auth.uid();
begin
  -- Authenticate and authorize the caller before triggering any global maintenance work.
  if v_driver_id is null or not exists (
    select 1 from public.driver_profiles dp
    where dp.user_id=v_driver_id and dp.verification_status='approved' and dp.online=true
  ) then
    raise exception 'केवल Approved और Online Driver ही Ride देख सकते हैं।';
  end if;
  perform public.expire_stale_unassigned_taxi_bookings();
  perform public.driver_advance_expired_local_taxi_dispatches();
  return query
  select b.* from public.bookings b
  where b.status='pending' and b.driver_id is null
    and b.scheduled_at>=now()-interval '5 minutes'
    and (
      (b.booking_type='outstation_personal'
       and b.fare_snapshot->>'driver_id'=v_driver_id::text
       and exists (
         select 1 from public.vehicles v
         where v.id=nullif(b.fare_snapshot->>'vehicle_id','')::uuid
           and v.driver_id=v_driver_id and v.active=true
           and v.verification_status='approved'
           and lower(v.category)=lower(b.vehicle_category)
       ))
      or
      (b.booking_type='local'
       and exists (
         select 1 from public.taxi_local_dispatch_sessions d
         where d.booking_id=b.id and d.status='offering'
           and d.current_driver_id=v_driver_id and d.offer_expires_at>now()
       )
       and exists (
         select 1 from public.vehicles v
         where v.driver_id=v_driver_id and v.active=true
           and v.verification_status='approved'
           and lower(v.category)=lower(b.vehicle_category)
       ))
    )
  order by b.scheduled_at asc
  limit 100;
end;
$$;

-- Server scheduler advances timed-out offers and periodically rechecks bookings
-- that previously had no eligible Driver, even if no Driver App is actively polling.
-- pg_cron uses standard cron expressions (minute granularity). The Driver App
-- polls every 15 seconds and advances 30-second offers promptly; this scheduled
-- sweep is the server-side fallback for abandoned/no-driver sessions.
select cron.schedule(
  'devbhoomi-local-taxi-dispatch-expiry',
  '* * * * *',
  'select public.driver_advance_expired_local_taxi_dispatches();'
);

-- Patch the existing acceptance routine rather than replacing its outstation fare lock,
-- overlap protection, subscription validation, audit trail, and vehicle checks.
do $$
declare v_def text; v_old text; v_new text;
begin
  select pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) into v_def;
  v_old := $old$
  ELSE
    IF NOT EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      WHERE dp.user_id=v_driver_id
        AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0
        AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
             OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
    ) THEN
      RAISE EXCEPTION 'Approved online driver with saved and authorized service areas is required';
    END IF;
    IF NOT EXISTS (
      SELECT 1
      FROM public.driver_profiles dp
      CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id)
      JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
      WHERE dp.user_id=v_driver_id
        AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR assigned.area_id=ANY(dp.admin_service_areas))
        AND lower(COALESCE(v_pickup_locality,''))=lower(sa.locality)
        AND (NULLIF(v_pickup_district,'') IS NULL OR lower(v_pickup_district)=lower(sa.district))
    ) THEN
      RAISE EXCEPTION 'यह Local Taxi Booking आपके चुने हुए जिले और Service Area में नहीं है।';
    END IF;
    SELECT v.id INTO v_vehicle_id
    FROM public.vehicles v
    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
      AND (v_category IS NULL OR lower(v.category)=lower(v_category))
    ORDER BY v.created_at ASC LIMIT 1;
    IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
  END IF;
$old$;
  v_new := $new$
  ELSE
    IF v_booking_type='local' THEN
      PERFORM 1 FROM public.taxi_local_dispatch_sessions d
      WHERE d.booking_id=p_booking_id AND d.status='offering'
        AND d.current_driver_id=v_driver_id AND d.offer_expires_at>now()
      FOR UPDATE;
      IF NOT FOUND THEN
        RAISE EXCEPTION 'यह 30 सेकंड का Ride Offer अब सक्रिय नहीं है।';
      END IF;
    END IF;
    -- Local and Sharing Drivers are not restricted by Admin-assigned service-area arrays.
    -- Revalidate an approved active vehicle of the booking category at acceptance time.
    SELECT v.id INTO v_vehicle_id
    FROM public.vehicles v
    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
      AND (v_category IS NULL OR lower(v.category)=lower(v_category))
    ORDER BY v.created_at ASC LIMIT 1;
    IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Expected local service-area acceptance block was not found; migration stopped safely';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  v_old := $old$  IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
$old$;
  v_new := $new$  IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
  IF v_booking_type='local' THEN
    UPDATE public.taxi_local_dispatch_attempts
       SET response='accepted',responded_at=now()
     WHERE booking_id=p_booking_id AND driver_id=v_driver_id AND response='offered';
    UPDATE public.taxi_local_dispatch_sessions
       SET status='accepted',current_driver_id=null,offer_expires_at=null,updated_at=now()
     WHERE booking_id=p_booking_id AND current_driver_id=v_driver_id;
  END IF;
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Could not locate acceptance success block; migration stopped safely';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  v_old := $old$  -- Serialize accept attempts per driver to prevent concurrent schedule-overlap races.
  PERFORM pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0));
$old$;
  v_new := $new$  -- Serialize accept attempts per driver to prevent concurrent schedule-overlap races.
  -- Match dispatch lock order: booking key first, then driver key.
  PERFORM pg_advisory_xact_lock(hashtextextended(p_booking_id::text, 1));
  PERFORM pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0));
$new$;
  if position(v_old in v_def)=0 then
    raise exception 'Could not locate acceptance advisory-lock block; migration stopped safely';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;

  -- Launch policy: subscriptions are disabled; Taxi acceptance must not require a subscription row.
  select pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) into v_def;
  v_old := $old$  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Subscription record missing. Admin must activate the Driver trial or Driver must purchase a plan.'; END IF;
  IF v_sub.exempt_by_admin IS DISTINCT FROM true
     AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now())
     AND NOT (v_sub.status='active' AND v_sub.current_period_end>now()) THEN
    RAISE EXCEPTION 'Subscription expired or inactive. Renew to accept new rides.';
  END IF;
$old$;
  v_new := '';
  if position(v_old in v_def)=0 then
    raise exception 'Subscription-disabled launch gate anchor not found; migration stopped safely';
  end if;
  v_def:=replace(v_def,v_old,v_new);
  execute v_def;
end $$;


create or replace function public.driver_get_my_local_taxi_offer_details()
returns table(booking_id uuid,offer_started_at timestamptz,offer_expires_at timestamptz,pickup_district text)
language plpgsql
stable
security definer
set search_path=public,pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  return query
  select d.booking_id,d.offer_started_at,d.offer_expires_at,d.pickup_district
  from public.taxi_local_dispatch_sessions d
  where d.current_driver_id=auth.uid() and d.status='offering'
    and d.offer_expires_at>now();
end;
$$;

revoke all on function public.driver_advance_local_taxi_dispatch(uuid) from public,anon,authenticated;
revoke all on function public.driver_advance_expired_local_taxi_dispatches() from public,anon,authenticated;
revoke all on function public.start_local_taxi_dispatch_after_booking() from public,anon,authenticated;
revoke all on function public.driver_pass_taxi_booking(uuid) from public,anon;
grant execute on function public.driver_pass_taxi_booking(uuid) to authenticated;
revoke all on function public.driver_list_open_taxi_bookings() from public,anon;
grant execute on function public.driver_list_open_taxi_bookings() to authenticated;
revoke all on function public.driver_accept_taxi_booking(uuid) from public,anon;
grant execute on function public.driver_accept_taxi_booking(uuid) to authenticated;

revoke all on function public.driver_get_my_local_taxi_offer_details() from public,anon;
grant execute on function public.driver_get_my_local_taxi_offer_details() to authenticated;

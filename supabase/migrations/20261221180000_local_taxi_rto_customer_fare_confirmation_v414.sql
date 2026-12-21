-- v414: Local Taxi RTO vehicle fare confirmation and sequential retry.
-- Reconstructed from the verified Free Staging function definitions.
-- Customer confirmation is required before final assignment when the approved
-- Driver vehicle's RTO fare differs from the estimate. Sharing and Outstation
-- Personal behavior remains outside this Local-only confirmation path.

ALTER TABLE public.taxi_local_dispatch_sessions
  DROP CONSTRAINT IF EXISTS taxi_local_dispatch_sessions_status_check;
ALTER TABLE public.taxi_local_dispatch_sessions
  ADD CONSTRAINT taxi_local_dispatch_sessions_status_check
  CHECK (status = ANY (ARRAY['queued'::text,'offering'::text,'fare_confirmation'::text,'accepted'::text,'no_drivers'::text,'cancelled'::text]));

ALTER TABLE public.taxi_local_dispatch_attempts
  DROP CONSTRAINT IF EXISTS taxi_local_dispatch_attempts_response_check;
ALTER TABLE public.taxi_local_dispatch_attempts
  ADD CONSTRAINT taxi_local_dispatch_attempts_response_check
  CHECK (response = ANY (ARRAY['offered'::text,'passed'::text,'timed_out'::text,'accepted'::text,'skipped'::text,'customer_declined'::text,'customer_timeout'::text]));

DROP INDEX IF EXISTS public.taxi_local_dispatch_one_active_driver_idx;
DROP INDEX IF EXISTS public.taxi_local_dispatch_one_active_offer_per_driver_idx;
CREATE UNIQUE INDEX taxi_local_dispatch_one_active_driver_idx
  ON public.taxi_local_dispatch_sessions(current_driver_id)
  WHERE current_driver_id IS NOT NULL AND status IN ('offering','fare_confirmation');

CREATE OR REPLACE FUNCTION public.driver_advance_local_taxi_dispatch(p_booking_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
if v_session.status='fare_confirmation' and v_session.offer_expires_at>now() then return 'fare_confirmation'; end if;
if v_session.status='fare_confirmation' and v_session.offer_expires_at<=now() then
update public.taxi_local_dispatch_attempts set response='customer_timeout',responded_at=now() where booking_id=p_booking_id and driver_id=v_session.current_driver_id and response='offered';
update public.bookings set fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)-'pending_driver_quote' where id=p_booking_id;
update public.taxi_local_dispatch_sessions set current_index=current_index+1,current_driver_id=null,offer_started_at=null,offer_expires_at=null,status='queued',updated_at=now() where booking_id=p_booking_id returning * into v_session;
end if;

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
join public.driver_subscriptions s on s.driver_id=dp.user_id
where dp.verification_status='approved' and dp.online=true
and p.updated_at>now()-interval '2 minutes' and p.district is not null and public.driver_is_eligible_for_district(dp.user_id,p.district) and public.driver_is_eligible_for_district(dp.user_id,v_session.pickup_district)
and p.latitude between -90 and 90 and p.longitude between -180 and 180
and v.active=true and v.verification_status='approved'
and lower(v.category)=lower(v_booking.vehicle_category)
and (s.exempt_by_admin=true or (s.status='trialing' and s.trial_ends_at>now()) or (s.status='active' and s.current_period_end>now()))
and not exists (
select 1 from public.taxi_local_dispatch_attempts tried
where tried.booking_id=p_booking_id and tried.driver_id=dp.user_id
)
and not exists (
select 1 from public.taxi_local_dispatch_sessions other_offer
where other_offer.booking_id<>p_booking_id
and other_offer.current_driver_id=dp.user_id
and other_offer.status IN ('offering','fare_confirmation') and other_offer.offer_expires_at>now()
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
and p.district is not null and public.driver_is_eligible_for_district(dp.user_id,p.district) and public.driver_is_eligible_for_district(dp.user_id,v_session.pickup_district)
and not exists (
select 1 from public.taxi_local_dispatch_sessions other_offer
where other_offer.booking_id<>p_booking_id
and other_offer.current_driver_id=v_driver
and other_offer.status IN ('offering','fare_confirmation') and other_offer.offer_expires_at>now()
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
select 1 from public.driver_subscriptions s
where s.driver_id=v_driver and (s.exempt_by_admin=true
or (s.status='trialing' and s.trial_ends_at>now())
or (s.status='active' and s.current_period_end>now()))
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
$function$


CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
v_driver_id uuid := auth.uid();
v_booking_type text;
v_category text;
v_pickup_locality text;
v_pickup_district text;
v_scheduled_at timestamptz;
v_vehicle_id uuid;
v_quoted_driver_id uuid;
v_quoted_vehicle_id uuid;
v_booking_distance_km numeric;
v_conflict boolean := false;
v_sub public.driver_subscriptions%ROWTYPE;
v_fare_snapshot jsonb; v_rto_fare_category text; v_ac_type text; v_fare_key text; v_local_terrain text; v_local_rate numeric; v_local_base numeric; v_local_minimum numeric; v_local_total numeric;
BEGIN
PERFORM public.expire_stale_unassigned_taxi_bookings();
IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
-- Serialize accept attempts per driver to prevent concurrent schedule-overlap races.
-- Match dispatch lock order: booking key first, then driver key.
PERFORM pg_advisory_xact_lock(hashtextextended(p_booking_id::text, 1));
PERFORM pg_advisory_xact_lock(hashtextextended(v_driver_id::text, 0));
IF NOT EXISTS (
SELECT 1 FROM public.driver_profiles dp
WHERE dp.user_id=v_driver_id
AND dp.verification_status='approved'
AND dp.online=true
) THEN
RAISE EXCEPTION 'Approved online driver required';
END IF;

SELECT b.booking_type,b.vehicle_category,b.fare_snapshot->>'pickup_locality',
b.fare_snapshot->>'district',b.scheduled_at,
NULLIF(b.fare_snapshot->>'driver_id','')::uuid,
NULLIF(b.fare_snapshot->>'vehicle_id','')::uuid,
NULLIF(b.fare_snapshot->>'distance_km','')::numeric
INTO v_booking_type,v_category,v_pickup_locality,v_pickup_district,
v_scheduled_at,v_quoted_driver_id,v_quoted_vehicle_id,v_booking_distance_km
FROM public.bookings b
WHERE b.id=p_booking_id
AND b.status='pending'
AND b.driver_id IS NULL
FOR UPDATE;

IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
SELECT b.fare_snapshot INTO v_fare_snapshot FROM public.bookings b WHERE b.id=p_booking_id;
IF v_scheduled_at<now()-interval '5 minutes' THEN RAISE EXCEPTION 'This ride has expired and can no longer be accepted'; END IF;

-- Prevent overlapping assigned rides; conservative duration estimate from verified route distance.
SELECT EXISTS (
SELECT 1 FROM public.bookings x
WHERE x.driver_id=v_driver_id AND x.id<>p_booking_id
AND x.status IN ('accepted','driver_arriving','ongoing')
AND tstzrange(x.scheduled_at, x.scheduled_at + make_interval(hours => greatest(2, ceil(COALESCE(NULLIF(x.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer + 1)), '[)')
&& tstzrange(v_scheduled_at, v_scheduled_at + make_interval(hours => greatest(2, ceil(COALESCE(v_booking_distance_km,35)/35)::integer + 1)), '[)')
) INTO v_conflict;
IF v_conflict THEN RAISE EXCEPTION 'आपकी दूसरी Taxi Booking का समय इस Ride से टकरा रहा है। पहले से Accepted Ride पूरी करें या दूसरी उपलब्ध तारीख चुनें।'; END IF;

IF v_booking_type='outstation_personal' THEN
IF v_quoted_driver_id IS DISTINCT FROM v_driver_id OR v_quoted_vehicle_id IS NULL THEN
RAISE EXCEPTION 'यह Personal Outstation Booking उस Driver के लिए नहीं है जिसका Fare Quote बना था।';
END IF;
SELECT v.id INTO v_vehicle_id
FROM public.vehicles v
WHERE v.id=v_quoted_vehicle_id
AND v.driver_id=v_driver_id
AND v.active=true
AND v.verification_status='approved'
AND lower(v.category)=lower(v_category)
FOR UPDATE;
IF v_vehicle_id IS NULL THEN
RAISE EXCEPTION 'Quoted vehicle अब Approved/Active नहीं है; Customer को नया Fare Quote लेना होगा।';
END IF;
ELSE
IF v_booking_type='local' THEN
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
WHERE d.booking_id=p_booking_id AND d.status='offering'
AND d.current_driver_id=v_driver_id AND d.offer_expires_at>now()
FOR UPDATE;
IF NOT FOUND THEN
RAISE EXCEPTION 'यह 30 सेकंड का Ride Offer अब सक्रिय नहीं है।';
END IF;
END IF;
IF NOT EXISTS (SELECT 1 FROM public.driver_subscriptions s WHERE s.driver_id=v_driver_id AND (s.exempt_by_admin=true OR (s.status='trialing' AND s.trial_ends_at>now()) OR (s.status='active' AND s.current_period_end>now()))) THEN RAISE EXCEPTION 'Driver subscription is not active or exempt'; END IF;
-- Local and Sharing Drivers are not restricted by Admin-assigned service-area arrays.
-- Revalidate an approved active vehicle of the booking category at acceptance time.
SELECT v.id,v.rto_fare_category,v.ac_type INTO v_vehicle_id,v_rto_fare_category,v_ac_type
FROM public.vehicles v
WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
AND (v_category IS NULL OR lower(v.category)=CASE WHEN lower(v_category)='innova_crysta' THEN 'suv_muv' ELSE lower(v_category) END)
ORDER BY v.created_at ASC LIMIT 1;
IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
END IF;



IF v_booking_type='local' AND lower(v_category) NOT IN ('scooter','bike','auto') THEN
  v_fare_key := CASE v_rto_fare_category
    WHEN 'sadharan' THEN CASE WHEN v_ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
    WHEN 'deluxe' THEN CASE WHEN v_ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END
    WHEN 'luxury' THEN 'luxury_non_ac' WHEN 'super_luxury' THEN 'super_luxury_non_ac' ELSE NULL END;
  IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Approved vehicle RTO Fare Class/AC Type is incomplete'; END IF;
  SELECT CASE WHEN lower(sa.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END INTO v_local_terrain
  FROM public.service_areas sa WHERE sa.active=true AND lower(v_pickup_locality) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
  IF v_local_terrain IS NULL THEN RAISE EXCEPTION 'Pickup Hilly/Plain classification is unavailable'; END IF;
  SELECT fr.per_km,fr.base_fare,fr.minimum_fare INTO v_local_rate,v_local_base,v_local_minimum
  FROM public.fare_rules fr WHERE fr.active=true AND fr.area_type=v_local_terrain AND lower(fr.vehicle_category)=v_fare_key AND fr.active_from<=now()
  ORDER BY fr.active_from DESC,fr.created_at DESC LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'Admin fare rule missing for % / %',v_local_terrain,v_fare_key; END IF;
  v_local_total:=round(greatest(coalesce(v_local_minimum,0),coalesce(v_local_base,0)+(coalesce(v_booking_distance_km,0)*coalesce(v_local_rate,0))),2);
  IF abs(v_local_total-coalesce((SELECT b.fare_quote FROM public.bookings b WHERE b.id=p_booking_id),0))>0.01 THEN
    UPDATE public.bookings SET fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)||jsonb_build_object('pending_driver_quote',
      jsonb_build_object('driver_id',v_driver_id,'vehicle_id',v_vehicle_id,'rto_fare_category',v_rto_fare_category,'ac_type',v_ac_type,
      'fare_key',v_fare_key,'terrain',v_local_terrain,'base_fare',v_local_base,'per_km_rate',v_local_rate,
      'minimum_fare',v_local_minimum,'distance_km',v_booking_distance_km,'total_fare',v_local_total,
      'quoted_at',now(),'expires_at',now()+interval '2 minutes'))
    WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Booking changed while preparing fare confirmation'; END IF;
    UPDATE public.taxi_local_dispatch_sessions SET status='fare_confirmation',offer_started_at=now(),
      offer_expires_at=now()+interval '2 minutes',updated_at=now()
    WHERE booking_id=p_booking_id AND current_driver_id=v_driver_id AND status='offering';
    IF NOT FOUND THEN RAISE EXCEPTION 'Driver offer expired before fare confirmation'; END IF;
    INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
    VALUES(p_booking_id,v_driver_id,'local_fare_confirmation_requested',jsonb_build_object('estimated_fare',v_fare_snapshot->>'total_fare','proposed_fare',v_local_total,'fare_key',v_fare_key,'terrain',v_local_terrain));
    RETURN true;
  END IF;
  UPDATE public.bookings SET fare_quote=v_local_total,
    fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)||jsonb_build_object('final_driver_quote',
      jsonb_build_object('driver_id',v_driver_id,'vehicle_id',v_vehicle_id,'rto_fare_category',v_rto_fare_category,
      'ac_type',v_ac_type,'fare_key',v_fare_key,'terrain',v_local_terrain,'base_fare',v_local_base,
      'per_km_rate',v_local_rate,'minimum_fare',v_local_minimum,'distance_km',v_booking_distance_km,'total_fare',v_local_total,'quoted_at',now()))
  WHERE id=p_booking_id;
END IF;
UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;

IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
IF v_booking_type='local' THEN
UPDATE public.taxi_local_dispatch_attempts
SET response='accepted',responded_at=now()
WHERE booking_id=p_booking_id AND driver_id=v_driver_id AND response='offered';
UPDATE public.taxi_local_dispatch_sessions
SET status='accepted',current_driver_id=null,offer_expires_at=null,updated_at=now()
WHERE booking_id=p_booking_id AND current_driver_id=v_driver_id;
END IF;

INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
VALUES(p_booking_id,v_driver_id,'accepted',
jsonb_build_object('vehicle_id',v_vehicle_id,'booking_type',v_booking_type,
'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district,
'fare_quote_driver_locked',v_booking_type='outstation_personal'));
INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,
jsonb_build_object('vehicle_id',v_vehicle_id,'booking_type',v_booking_type,
'pickup_area_checked',v_booking_type<>'outstation_personal',
'fare_quote_driver_locked',v_booking_type='outstation_personal'));
RETURN true;
END;
$function$


CREATE OR REPLACE FUNCTION public.customer_respond_local_taxi_fare(p_booking_id uuid, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_booking public.bookings%ROWTYPE; v_session public.taxi_local_dispatch_sessions%ROWTYPE; v_quote jsonb; v_driver uuid; v_vehicle uuid;
BEGIN
IF auth.uid() IS NULL OR p_accept IS NULL THEN RAISE EXCEPTION 'Login and fare choice required'; END IF;
PERFORM pg_advisory_xact_lock(hashtextextended(p_booking_id::text,1));
SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id AND customer_id=auth.uid() FOR UPDATE;
IF NOT FOUND OR v_booking.booking_type<>'local' THEN RAISE EXCEPTION 'Local Taxi booking not found'; END IF;
SELECT * INTO v_session FROM public.taxi_local_dispatch_sessions WHERE booking_id=p_booking_id FOR UPDATE;
IF NOT FOUND OR v_session.status<>'fare_confirmation' THEN RAISE EXCEPTION 'Fare confirmation is no longer pending'; END IF;
v_quote:=coalesce(v_booking.fare_snapshot->'pending_driver_quote','{}'::jsonb);
v_driver:=nullif(v_quote->>'driver_id','')::uuid; v_vehicle:=nullif(v_quote->>'vehicle_id','')::uuid;
IF v_driver IS NULL OR v_vehicle IS NULL THEN RAISE EXCEPTION 'Pending Driver quote missing'; END IF;
IF v_session.offer_expires_at<=now() OR nullif(v_quote->>'expires_at','')::timestamptz<=now() THEN
PERFORM public.driver_advance_local_taxi_dispatch(p_booking_id);
RETURN jsonb_build_object('status','expired','message','समय समाप्त; अगला Driver खोजा जा रहा है।');
END IF;
IF p_accept THEN
IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp JOIN public.vehicles v ON v.driver_id=dp.user_id
WHERE dp.user_id=v_driver AND dp.verification_status='approved' AND v.id=v_vehicle AND v.active=true AND v.verification_status='approved')
THEN RAISE EXCEPTION 'Driver or vehicle approval changed'; END IF;
UPDATE public.bookings SET driver_id=v_driver,vehicle_id=v_vehicle,fare_quote=(v_quote->>'total_fare')::numeric,
fare_snapshot=(coalesce(fare_snapshot,'{}'::jsonb)-'pending_driver_quote')||jsonb_build_object('final_driver_quote',v_quote,'customer_fare_confirmed_at',now()),status='accepted'
WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
IF NOT FOUND THEN RAISE EXCEPTION 'Booking no longer available'; END IF;
UPDATE public.taxi_local_dispatch_attempts SET response='accepted',responded_at=now() WHERE booking_id=p_booking_id AND driver_id=v_driver AND response='offered';
UPDATE public.taxi_local_dispatch_sessions SET status='accepted',current_driver_id=null,offer_expires_at=null,updated_at=now() WHERE booking_id=p_booking_id AND current_driver_id=v_driver;
INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(p_booking_id,auth.uid(),'local_fare_confirmed',jsonb_build_object('driver_id',v_driver,'vehicle_id',v_vehicle,'fare_quote',(v_quote->>'total_fare')::numeric));
INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'customer_confirmed_local_taxi_fare','booking',p_booking_id,jsonb_build_object('driver_id',v_driver,'vehicle_id',v_vehicle,'fare_quote',(v_quote->>'total_fare')::numeric));
INSERT INTO public.notifications(user_id,title,body) VALUES(v_driver,'Customer ने Local Taxi किराया स्वीकार किया','Customer ने आपका RTO Fare स्वीकार कर लिया है।');
RETURN jsonb_build_object('status','accepted','fare_quote',(v_quote->>'total_fare')::numeric);
END IF;
UPDATE public.taxi_local_dispatch_attempts SET response='customer_declined',responded_at=now() WHERE booking_id=p_booking_id AND driver_id=v_driver AND response='offered';
UPDATE public.bookings SET fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)-'pending_driver_quote' WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
UPDATE public.taxi_local_dispatch_sessions SET status='queued',current_index=current_index+1,current_driver_id=null,offer_started_at=null,offer_expires_at=null,updated_at=now() WHERE booking_id=p_booking_id AND current_driver_id=v_driver;
INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(p_booking_id,auth.uid(),'local_fare_declined',jsonb_build_object('driver_id',v_driver,'proposed_fare',(v_quote->>'total_fare')::numeric));
INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'customer_declined_local_taxi_fare','booking',p_booking_id,jsonb_build_object('driver_id',v_driver,'proposed_fare',(v_quote->>'total_fare')::numeric));
PERFORM public.driver_advance_local_taxi_dispatch(p_booking_id);
RETURN jsonb_build_object('status','declined','message','अगला उपलब्ध Driver खोजा जा रहा है।');
END; $function$


CREATE OR REPLACE FUNCTION public.driver_get_my_local_taxi_acceptance_status(p_booking_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_booking public.bookings%ROWTYPE; v_session public.taxi_local_dispatch_sessions%ROWTYPE;
BEGIN
IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id;
IF NOT FOUND OR v_booking.booking_type<>'local' THEN RETURN jsonb_build_object('status','accepted','fare_confirmation_required',false); END IF;
SELECT * INTO v_session FROM public.taxi_local_dispatch_sessions WHERE booking_id=p_booking_id;
IF v_session.current_driver_id=auth.uid() AND v_session.status='fare_confirmation' THEN
RETURN jsonb_build_object('status','fare_confirmation','fare_confirmation_required',true,'proposed_fare',(v_booking.fare_snapshot->'pending_driver_quote'->>'total_fare')::numeric,'expires_at',v_session.offer_expires_at);
END IF;
IF v_booking.driver_id=auth.uid() AND v_booking.status='accepted' THEN RETURN jsonb_build_object('status','accepted','fare_confirmation_required',false); END IF;
RETURN jsonb_build_object('status','not_assigned','fare_confirmation_required',false);
END; $function$


REVOKE ALL ON FUNCTION public.customer_respond_local_taxi_fare(uuid,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_respond_local_taxi_fare(uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_get_my_local_taxi_acceptance_status(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_get_my_local_taxi_acceptance_status(uuid) TO authenticated;

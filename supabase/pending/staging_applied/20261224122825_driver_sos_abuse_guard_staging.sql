-- Staging-only guard: source hash and quiescent test data must match reviewed state.
do $$ begin
 if md5(pg_get_functiondef('public.create_driver_sos_incident(uuid,double precision,double precision,double precision,text,uuid)'::regprocedure)) <> 'aeff80a1ad158bedfeedb9e1ff0c4d0d'
 or md5(pg_get_functiondef('public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text)'::regprocedure)) <> '1a6b3a780e8deba1958fcc36a4b77e8d'
 or exists(select 1 from public.sos_incidents)
 or exists(select 1 from public.device_push_tokens)
 or exists(select 1 from private.sos_push_delivery_queue)
 or exists(select 1 from private.sos_alarm_device_readiness)
 or exists(select 1 from cron.job)
 then raise exception 'Staging SOS precondition changed'; end if;
end $$;
-- REVIEW CANDIDATE ONLY. Do not apply to hosted staging or production without approval.
-- Derived from the verified staging Driver SOS RPC; same existing signature and recipients.
CREATE OR REPLACE FUNCTION public.create_driver_sos_incident(p_trip_id uuid, p_latitude double precision DEFAULT NULL::double precision, p_longitude double precision DEFAULT NULL::double precision, p_accuracy_meters double precision DEFAULT NULL::double precision, p_user_note text DEFAULT NULL::text, p_idempotency_key uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_trip public.shared_taxi_trips%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_owner_id uuid;
  v_incident_id uuid;
  v_existing_trip uuid;
  v_existing_source text;
  v_now timestamptz;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_trip_id is null or p_idempotency_key is null then
    raise exception 'Trip and idempotency key are required' using errcode = '22023';
  end if;
  if (p_latitude is null) <> (p_longitude is null)
     or (p_latitude is not null and p_latitude not between -90 and 90)
     or (p_longitude is not null and p_longitude not between -180 and 180)
     or (p_accuracy_meters is not null and (p_accuracy_meters < 0 or p_accuracy_meters > 100000)) then
    raise exception 'Invalid SOS location data' using errcode = '22023';
  end if;

  -- Serialize all requests from the same actor, not just the same client UUID.
  -- This protects the short duplicate window even for simultaneous fresh keys.
  perform pg_advisory_xact_lock(hashtextextended('dsafar:driver_sos:' || v_actor::text, 0));

  -- Exact retries of a previously recorded SOS return the original ID even
  -- after a trip ends. A key cannot be reused to refer to a different trip.
  select si.id, si.trip_id, si.source into v_incident_id, v_existing_trip, v_existing_source
    from public.sos_incidents si
   where si.actor_id = v_actor and si.idempotency_key = p_idempotency_key
   limit 1;
  if found then
    if v_existing_trip is distinct from p_trip_id or v_existing_source is distinct from 'driver_sos' then
      raise exception 'SOS request key belongs to another incident' using errcode = '22023';
    end if;
    return v_incident_id;
  end if;

  select t.* into v_trip
    from public.shared_taxi_trips t
   where t.id = p_trip_id and t.driver_id = v_actor
   for share;
  if not found then
    raise exception 'Trip is not assigned to the current driver' using errcode = '42501';
  end if;
  -- Match the existing app: trip-specific Driver SOS is shown only when started.
  -- No GPS, active subscription, service switch or current document approval is
  -- required for an already-started trip emergency.
  if v_trip.status is distinct from 'started' then
    raise exception 'Driver SOS requires a started Sharing Trip' using errcode = '42501';
  end if;

  select v.* into v_vehicle
    from public.vehicles v
   where v.id = v_trip.vehicle_id and v.driver_id = v_actor
   for share;
  if not found then
    raise exception 'Assigned vehicle record not found' using errcode = 'P0002';
  end if;
  v_owner_id := v_vehicle.owner_id;
  v_now := clock_timestamp();

  -- Reuse only a recent still-open incident from this actor AND this trip.
  -- Never rate-reject a different trip or a new emergency after Admin closure.
  -- The initial incident remains visible, and the app's independent 112
  -- dialer is unchanged. There is no additional hard limit on SOS creation.
  select si.id into v_incident_id
    from public.sos_incidents si
   where si.actor_id = v_actor
     and si.trip_id = v_trip.id
     and si.source = 'driver_sos'
     and si.status in ('open','acknowledged')
     and si.created_at > v_now - interval '60 seconds'
   order by si.created_at desc, si.id
   limit 1
   for share;
  if found then return v_incident_id; end if;

  insert into public.sos_incidents
    (customer_id, actor_id, driver_id, vehicle_id, owner_id, trip_id,
     booking_id, vehicle_registration_snapshot, source, user_note,
     location_latitude, location_longitude, location_accuracy_meters, idempotency_key, created_at)
  select null, v_actor, v_actor, v_trip.vehicle_id, v_owner_id, v_trip.id,
         null, v.registration_number, 'driver_sos',
         nullif(trim(coalesce(p_user_note,'')), ''),
         p_latitude, p_longitude, p_accuracy_meters, p_idempotency_key, v_now
    from public.vehicles v
   where v.id = v_trip.vehicle_id and v.driver_id = v_actor
  returning id into v_incident_id;

  if v_incident_id is null then
    raise exception 'Assigned vehicle record not found' using errcode = 'P0002';
  end if;

  insert into public.audit_logs (actor_id, action, target_type, target_id, metadata)
  values (v_actor, 'driver_sos_triggered', 'sos_incident', v_incident_id,
          jsonb_build_object('trip_id', v_trip.id, 'vehicle_id', v_trip.vehicle_id));

  -- Recipients are derived from trusted trip/vehicle/admin relationships, never client IDs.
  insert into public.notifications (user_id, title, body, entity_type, entity_id, metadata)
  select distinct recipients.user_id,
         'Driver SOS emergency',
         'The assigned driver has triggered an SOS alert. Please check the trip immediately.',
         'sos_incident',
         v_incident_id,
         jsonb_build_object('incident_id', v_incident_id, 'trip_id', v_trip.id,
                            'vehicle_registration', v.registration_number)
    from (
      select v_owner_id as user_id where v_owner_id is not null
      union
      select sb.customer_id
        from public.shared_taxi_bookings sb
       where sb.trip_id = v_trip.id
         and lower(sb.status) not in ('cancelled','canceled','rejected')
      union
      select aa.user_id
        from public.admin_accounts aa
       where aa.active = true
         and (lower(aa.admin_level) = 'owner'
              or (lower(aa.admin_level) = 'operator'
                  and jsonb_typeof(aa.permission_set) = 'array'
                  and aa.permission_set ? 'complaints'))
    ) recipients
    cross join public.vehicles v
   where v.id = v_trip.vehicle_id
     and recipients.user_id is not null
     and recipients.user_id <> v_actor;

  return v_incident_id;
end;
$function$;

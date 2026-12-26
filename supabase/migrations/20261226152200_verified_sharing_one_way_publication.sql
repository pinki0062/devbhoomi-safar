-- Add verified duration for new one-way Sharing departures, leaving old records untouched.
CREATE TABLE IF NOT EXISTS private.sharing_verified_one_way_intervals(
 trip_id uuid PRIMARY KEY REFERENCES public.shared_taxi_trips(id),
 duration_minutes integer NOT NULL CHECK(duration_minutes BETWEEN 1 AND 2880)
);
ALTER TABLE private.sharing_verified_one_way_intervals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.sharing_verified_one_way_intervals FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.round_trip_conflicts(p_driver uuid,p_vehicle uuid,p_start timestamptz,p_end timestamptz,
 p_exclude_booking uuid,p_exclude_trip uuid,p_exclude_route uuid,p_include_legacy boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
 IF p_start IS NULL OR p_end IS NULL OR p_end<=p_start THEN RAISE EXCEPTION 'Invalid reservation interval'; END IF;
 RETURN EXISTS (
  SELECT 1 FROM public.bookings b
  WHERE b.id IS DISTINCT FROM p_exclude_booking AND b.status IN ('pending','accepted','driver_arriving','ongoing')
   AND (coalesce(b.driver_id,nullif(b.fare_snapshot->>'driver_id','')::uuid)=p_driver OR b.registered_driver_id=p_driver OR coalesce(b.vehicle_id,nullif(b.fare_snapshot->>'vehicle_id','')::uuid)=p_vehicle)
   AND (p_include_legacy OR b.fare_snapshot->'round_trip' IS NOT NULL)
   AND (b.status='ongoing' OR tstzrange(least(b.scheduled_at,coalesce((b.fare_snapshot->'round_trip'->>'reserved_from')::timestamptz,b.scheduled_at)), greatest(b.scheduled_at+interval '1 minute',
      coalesce((b.fare_snapshot->'round_trip'->>'return_end_at')::timestamptz,
        b.scheduled_at+make_interval(hours=>greatest(2,ceil(coalesce(nullif(b.fare_snapshot->>'distance_km','')::numeric,35)/35)::integer+1)))),'[)') && tstzrange(p_start,p_end,'[)'))
 ) OR EXISTS (
  SELECT 1 FROM private.sharing_round_trip_pairs pair
  JOIN public.shared_taxi_trips o ON o.id=pair.outbound_trip_id
  JOIN public.shared_taxi_trips r ON r.id=pair.return_trip_id
  WHERE (o.driver_id=p_driver OR o.vehicle_id=p_vehicle) AND (o.status IN ('scheduled','started') OR r.status IN ('scheduled','started'))
   AND (p_exclude_trip IS NULL OR p_exclude_trip NOT IN (o.id,r.id))
   AND (o.status='started' OR r.status='started' OR tstzrange(o.departure_at,r.departure_at+make_interval(mins=>pair.return_duration_minutes),'[)') && tstzrange(p_start,p_end,'[)'))
 ) OR EXISTS (
  SELECT 1 FROM private.sharing_verified_one_way_intervals i
  JOIN public.shared_taxi_trips t ON t.id=i.trip_id
  WHERE t.id IS DISTINCT FROM p_exclude_trip AND (t.driver_id=p_driver OR t.vehicle_id=p_vehicle)
   AND t.status IN ('scheduled','started')
   AND (t.status='started' OR tstzrange(t.departure_at,t.departure_at+make_interval(mins=>i.duration_minutes),'[)') && tstzrange(p_start,p_end,'[)'))
 ) OR (p_include_legacy AND EXISTS (
  SELECT 1 FROM public.shared_taxi_trips t
  WHERE t.id IS DISTINCT FROM p_exclude_trip AND (t.driver_id=p_driver OR t.vehicle_id=p_vehicle) AND t.status IN ('scheduled','started')
   AND NOT EXISTS (SELECT 1 FROM private.sharing_round_trip_pairs p WHERE t.id IN (p.outbound_trip_id,p.return_trip_id))
   AND NOT EXISTS (SELECT 1 FROM private.sharing_verified_one_way_intervals i WHERE i.trip_id=t.id)
   AND (t.status='started' OR tstzrange(t.departure_at,t.departure_at+interval '48 hours','[)') && tstzrange(p_start,p_end,'[)'))
 )) OR (p_include_legacy AND EXISTS (
  SELECT 1 FROM public.driver_personal_outstation_routes r
  WHERE r.active AND r.id IS DISTINCT FROM p_exclude_route AND (r.driver_id=p_driver OR r.vehicle_id=p_vehicle)
   AND tstzrange(r.departure_at,r.departure_at+make_interval(mins=>greatest(1,r.route_duration_minutes)),'[)') && tstzrange(p_start,p_end,'[)')
 ));
END $$;
REVOKE ALL ON FUNCTION private.round_trip_conflicts(uuid,uuid,timestamptz,timestamptz,uuid,uuid,uuid,boolean) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.guard_sharing_round_trip_departure() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_start timestamptz:=NEW.departure_at; v_end timestamptz; v_pair record; v_one_way_minutes integer;
BEGIN
 IF NEW.status NOT IN ('scheduled','started') THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' AND NEW.departure_at IS NOT DISTINCT FROM OLD.departure_at AND NEW.driver_id IS NOT DISTINCT FROM OLD.driver_id AND NEW.vehicle_id IS NOT DISTINCT FROM OLD.vehicle_id AND NEW.status IS NOT DISTINCT FROM OLD.status THEN RETURN NEW; END IF;
 PERFORM private.round_trip_lock(NEW.driver_id,NEW.vehicle_id);
 SELECT p.*,o.departure_at outbound_at,o.status outbound_status,r.departure_at return_at INTO v_pair FROM private.sharing_round_trip_pairs p JOIN public.shared_taxi_trips o ON o.id=p.outbound_trip_id JOIN public.shared_taxi_trips r ON r.id=p.return_trip_id WHERE NEW.id IN (p.outbound_trip_id,p.return_trip_id);
 IF FOUND THEN
  IF TG_OP='UPDATE' AND (NEW.departure_at IS DISTINCT FROM OLD.departure_at OR NEW.driver_id IS DISTINCT FROM OLD.driver_id OR NEW.vehicle_id IS DISTINCT FROM OLD.vehicle_id) THEN RAISE EXCEPTION 'Linked Sharing trip schedule is immutable'; END IF;
  IF NEW.status='started' AND NEW.id=v_pair.return_trip_id AND (v_pair.outbound_status NOT IN ('completed','cancelled') OR now()<v_pair.return_at) THEN RAISE EXCEPTION 'Return trip can start only after outbound completion and return departure time'; END IF;
  v_start:=v_pair.outbound_at;v_end:=v_pair.return_at+make_interval(mins=>v_pair.return_duration_minutes);
 ELSE
  SELECT duration_minutes INTO v_one_way_minutes FROM private.sharing_verified_one_way_intervals WHERE trip_id=NEW.id;
  IF FOUND THEN
   IF TG_OP='UPDATE' AND (NEW.departure_at IS DISTINCT FROM OLD.departure_at OR NEW.driver_id IS DISTINCT FROM OLD.driver_id OR NEW.vehicle_id IS DISTINCT FROM OLD.vehicle_id) THEN RAISE EXCEPTION 'Verified Sharing schedule is immutable';END IF;
   v_end:=NEW.departure_at+make_interval(mins=>v_one_way_minutes);
  ELSIF coalesce(auth.jwt()->>'role','')='service_role' AND nullif(current_setting('dsafar.verified_round_trip_end',true),'') IS NOT NULL THEN
   v_end:=current_setting('dsafar.verified_round_trip_end',true)::timestamptz;
  ELSE v_end:=NEW.departure_at+interval '48 hours'; END IF;
 END IF;
 IF private.round_trip_conflicts(NEW.driver_id,NEW.vehicle_id,v_start,v_end,NULL,NEW.id,NULL,false) THEN RAISE EXCEPTION 'Departure conflicts with an existing round-trip reservation'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_sharing_round_trip_departure() FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION private.publish_verified_sharing_one_way(
 p_driver_id uuid,p_vehicle_id uuid,p_pickup text,p_drop text,p_departure timestamptz,p_total_seats integer,
 p_distance numeric,p_duration_minutes integer,p_pickup_lat double precision,p_pickup_lng double precision,
 p_drop_lat double precision,p_drop_lng double precision,p_pickup_place text,p_drop_place text,p_pickup_area uuid
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_trip uuid;v_end timestamptz;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_driver_id IS NULL THEN RAISE EXCEPTION 'Server verified driver required';END IF;
 PERFORM set_config('request.jwt.claim.sub',p_driver_id::text,true);
 IF auth.uid() IS DISTINCT FROM p_driver_id THEN RAISE EXCEPTION 'Driver identity mismatch';END IF;
 IF p_departure IS NULL OR p_departure<now()+interval '2 hours' OR p_distance IS NULL OR p_distance<=0 OR p_distance>2000 OR p_duration_minutes IS NULL OR p_duration_minutes NOT BETWEEN 1 AND 2880 THEN RAISE EXCEPTION 'Invalid verified departure, distance or duration'; END IF;
 IF p_pickup_area IS NULL OR (public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng)->>'id')::uuid IS DISTINCT FROM p_pickup_area THEN RAISE EXCEPTION 'Verified pickup service area required';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 PERFORM private.round_trip_lock(p_driver_id,p_vehicle_id);
 v_end:=p_departure+make_interval(mins=>p_duration_minutes);
 IF private.round_trip_conflicts(p_driver_id,p_vehicle_id,p_departure,v_end,NULL,NULL,NULL,true) THEN RAISE EXCEPTION 'Existing driver or vehicle reservation overlaps';END IF;
 PERFORM set_config('dsafar.verified_round_trip_end',v_end::text,true);
 v_trip:=public.create_sharing_trip_from_approved_seat_layout(p_vehicle_id,p_pickup,p_drop,p_departure,p_total_seats,p_distance,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_pickup_area);
 INSERT INTO private.sharing_verified_one_way_intervals VALUES(v_trip,p_duration_minutes);
 PERFORM set_config('dsafar.verified_round_trip_end','',true);
 RETURN v_trip;
END $$;
REVOKE ALL ON FUNCTION private.publish_verified_sharing_one_way(uuid,uuid,text,text,timestamptz,integer,numeric,integer,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.publish_verified_sharing_one_way(uuid,uuid,text,text,timestamptz,integer,numeric,integer,double precision,double precision,double precision,double precision,text,text,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.publish_verified_sharing_one_way(
 p_driver_id uuid,p_vehicle_id uuid,p_pickup text,p_drop text,p_departure timestamptz,p_total_seats integer,
 p_distance numeric,p_duration_minutes integer,p_pickup_lat double precision,p_pickup_lng double precision,
 p_drop_lat double precision,p_drop_lng double precision,p_pickup_place text,p_drop_place text,p_pickup_area uuid
) RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.publish_verified_sharing_one_way($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
$$;
REVOKE ALL ON FUNCTION public.publish_verified_sharing_one_way(uuid,uuid,text,text,timestamptz,integer,numeric,integer,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.publish_verified_sharing_one_way(uuid,uuid,text,text,timestamptz,integer,numeric,integer,double precision,double precision,double precision,double precision,text,text,uuid) TO service_role;
-- Legacy publication overloads accept caller-supplied distance: keep available to trusted server only.
DO $$DECLARE f record;BEGIN
 FOR f IN SELECT p.oid::regprocedure sig FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('create_sharing_trip','create_sharing_trip_from_approved_seat_layout')
 LOOP
  EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC,anon,authenticated',f.sig);
  EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role',f.sig);
 END LOOP;
END $$;

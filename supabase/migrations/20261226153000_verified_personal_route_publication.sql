-- Preserve approved driver rules, but only trusted Edge may publish route metrics.
CREATE OR REPLACE FUNCTION private.publish_verified_personal_route(
 p_driver_id uuid,p_vehicle_id uuid,p_pickup text,p_drop text,p_pickup_place text,p_drop_place text,
 p_pickup_lat double precision,p_pickup_lng double precision,p_drop_lat double precision,p_drop_lng double precision,
 p_departure timestamptz,p_distance numeric,p_minutes integer,p_pickup_area uuid
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_driver_id IS NULL THEN RAISE EXCEPTION 'Server verified driver required';END IF;
 PERFORM set_config('request.jwt.claim.sub',p_driver_id::text,true);
 IF auth.uid() IS DISTINCT FROM p_driver_id THEN RAISE EXCEPTION 'Driver identity mismatch';END IF;
 IF p_departure IS NULL OR p_departure<now()+interval '15 minutes' OR p_distance IS NULL OR p_distance<=0 OR p_distance>2000 OR p_minutes IS NULL OR p_minutes NOT BETWEEN 1 AND 2880 THEN RAISE EXCEPTION 'Invalid verified route distance or time';END IF;
 IF p_pickup_area IS NULL OR (public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng)->>'id')::uuid IS DISTINCT FROM p_pickup_area THEN RAISE EXCEPTION 'Verified pickup service area required';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required';END IF;
 PERFORM private.round_trip_lock(p_driver_id,p_vehicle_id);
 IF private.round_trip_conflicts(p_driver_id,p_vehicle_id,p_departure,p_departure+make_interval(mins=>p_minutes),NULL,NULL,NULL,true) THEN RAISE EXCEPTION 'Existing driver or vehicle reservation overlaps';END IF;
 RETURN public.driver_publish_personal_outstation_route(p_vehicle_id,p_pickup,p_drop,p_pickup_place,p_drop_place,p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_departure,p_distance,p_minutes);
END $$;
REVOKE ALL ON FUNCTION private.publish_verified_personal_route(uuid,uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.publish_verified_personal_route(uuid,uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer,uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.publish_verified_personal_route(
 p_driver_id uuid,p_vehicle_id uuid,p_pickup text,p_drop text,p_pickup_place text,p_drop_place text,
 p_pickup_lat double precision,p_pickup_lng double precision,p_drop_lat double precision,p_drop_lng double precision,
 p_departure timestamptz,p_distance numeric,p_minutes integer,p_pickup_area uuid
) RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.publish_verified_personal_route($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
$$;
REVOKE ALL ON FUNCTION public.publish_verified_personal_route(uuid,uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.publish_verified_personal_route(uuid,uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer,uuid) TO service_role;
REVOKE EXECUTE ON FUNCTION public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer) TO service_role;

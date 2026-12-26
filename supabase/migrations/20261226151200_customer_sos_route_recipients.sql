-- Existing customer SOS API/signature preserved. Server derives recipients from
-- a uniquely owned active booking, never from client-assigned driver IDs.
-- No external call or push activation in this migration.
CREATE OR REPLACE FUNCTION private.create_customer_sos_incident_with_route(
 p_booking_id uuid DEFAULT NULL,p_latitude double precision DEFAULT NULL,p_longitude double precision DEFAULT NULL,
 p_accuracy_meters double precision DEFAULT NULL,p_user_note text DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); result_id uuid; chosen record; v_booking uuid:=p_booking_id; v_trip uuid;
 v_driver uuid; v_vehicle uuid; v_owner uuid; v_registration text;
BEGIN
 IF u IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
 IF (p_latitude IS NULL)<>(p_longitude IS NULL) OR (p_latitude IS NOT NULL AND p_latitude NOT BETWEEN -90 AND 90)
 OR (p_longitude IS NOT NULL AND p_longitude NOT BETWEEN -180 AND 180)
 OR (p_accuracy_meters IS NOT NULL AND p_accuracy_meters NOT BETWEEN 0 AND 100000) THEN RAISE EXCEPTION 'Invalid SOS location data' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtext('customer_sos:'||u::text));
 IF p_booking_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.bookings b WHERE b.id=p_booking_id AND b.customer_id=u) THEN RAISE EXCEPTION 'Booking does not belong to the current customer' USING ERRCODE='42501'; END IF;
 SELECT x.*,count(*) OVER() AS matches INTO chosen FROM (
   SELECT b.id booking,b.vehicle_id vehicle,coalesce(b.actual_driver_id,b.driver_id) driver,NULL::uuid trip
   FROM public.bookings b WHERE b.customer_id=u AND b.status IN ('accepted','driver_arriving','ongoing')
    AND coalesce(b.actual_driver_id,b.driver_id) IS NOT NULL AND b.vehicle_id IS NOT NULL
    AND (p_booking_id IS NULL OR b.id=p_booking_id)
   UNION ALL
   SELECT DISTINCT NULL::uuid,t.vehicle_id,t.driver_id,t.id FROM public.shared_taxi_bookings sb
   JOIN public.shared_taxi_trips t ON t.id=sb.trip_id
   WHERE p_booking_id IS NULL AND sb.customer_id=u AND sb.status='confirmed' AND t.status='started'
 ) x LIMIT 1;
 -- When ambiguous, retain general admin-only SOS. Never guess a ride or block emergency help.
 IF FOUND AND chosen.matches=1 THEN
   v_booking:=chosen.booking;v_trip:=chosen.trip;v_driver:=chosen.driver;v_vehicle:=chosen.vehicle;
   SELECT v.owner_id,v.registration_number INTO v_owner,v_registration FROM public.vehicles v WHERE v.id=v_vehicle;
 END IF;
 SELECT si.id INTO result_id FROM public.sos_incidents si
 WHERE si.customer_id=u AND si.source='customer_sos' AND si.status IN ('open','acknowledged')
 AND si.booking_id IS NOT DISTINCT FROM v_booking AND si.trip_id IS NOT DISTINCT FROM v_trip
 AND si.created_at>now()-interval '5 minutes' ORDER BY si.created_at DESC LIMIT 1;
 IF FOUND THEN RETURN result_id;END IF;
 INSERT INTO public.sos_incidents(customer_id,actor_id,booking_id,trip_id,driver_id,vehicle_id,owner_id,vehicle_registration_snapshot,source,user_note,location_latitude,location_longitude,location_accuracy_meters)
 VALUES(u,u,v_booking,v_trip,v_driver,v_vehicle,v_owner,v_registration,'customer_sos',nullif(left(btrim(coalesce(p_user_note,'')),1000),''),p_latitude,p_longitude,p_accuracy_meters)
 RETURNING id INTO result_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(u,'customer_sos_triggered','sos_incident',result_id,jsonb_build_object('booking_id',v_booking,'trip_id',v_trip));
 INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
 SELECT DISTINCT r.user_id,'New SOS emergency incident','A customer has triggered SOS. Review the associated ride or Safety Center immediately.','sos_incident',result_id,
 jsonb_build_object('incident_id',result_id,'booking_id',v_booking,'trip_id',v_trip)
 FROM (
   SELECT v_driver AS user_id WHERE v_driver IS NOT NULL
   UNION SELECT v_owner WHERE v_owner IS NOT NULL
   UNION SELECT aa.user_id FROM public.admin_accounts aa WHERE aa.active AND (aa.admin_level='owner' OR (aa.admin_level='operator' AND jsonb_typeof(aa.permission_set)='array' AND aa.permission_set?'complaints'))
 ) r WHERE r.user_id<>u;
 RETURN result_id;
END $$;
REVOKE ALL ON FUNCTION private.create_customer_sos_incident_with_route(uuid,double precision,double precision,double precision,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.create_customer_sos_incident_with_route(uuid,double precision,double precision,double precision,text) TO authenticated;
CREATE OR REPLACE FUNCTION public.create_customer_sos_incident(
 p_booking_id uuid DEFAULT NULL,p_latitude double precision DEFAULT NULL,p_longitude double precision DEFAULT NULL,
 p_accuracy_meters double precision DEFAULT NULL,p_user_note text DEFAULT NULL
) RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.create_customer_sos_incident_with_route(p_booking_id,p_latitude,p_longitude,p_accuracy_meters,p_user_note)
$$;
REVOKE ALL ON FUNCTION public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.create_customer_sos_incident(uuid,double precision,double precision,double precision,text) TO authenticated;

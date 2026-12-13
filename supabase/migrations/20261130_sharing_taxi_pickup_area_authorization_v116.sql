ALTER TABLE public.shared_taxi_trips
 ADD COLUMN IF NOT EXISTS pickup_service_area_id uuid REFERENCES public.service_areas(id) ON DELETE RESTRICT,
 ADD COLUMN IF NOT EXISTS pickup_district text,
 ADD COLUMN IF NOT EXISTS pickup_locality text;

CREATE INDEX IF NOT EXISTS shared_taxi_trips_pickup_service_area_idx
 ON public.shared_taxi_trips(pickup_service_area_id, status, departure_at);

CREATE OR REPLACE FUNCTION public.create_sharing_trip(
 p_vehicle_id uuid,p_pickup text,p_drop_location text,p_departure_at timestamptz,
 p_total_seats integer,p_fare_per_seat numeric,
 p_pickup_latitude double precision,p_pickup_longitude double precision,
 p_drop_latitude double precision,p_drop_longitude double precision,
 p_pickup_place_id text,p_drop_place_id text,
 p_pickup_service_area_id uuid
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_trip_id uuid; v_vehicle_seats integer; v_area public.service_areas%ROWTYPE;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN RAISE EXCEPTION 'Pickup and drop are required'; END IF;
 IF p_departure_at IS NULL OR p_departure_at < now()+interval '2 hours' THEN RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure'; END IF;
 IF p_total_seats IS NULL OR p_total_seats<=0 OR p_fare_per_seat IS NULL OR p_fare_per_seat<=0 THEN RAISE EXCEPTION 'Invalid seats or fare'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true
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
 IF NOT FOUND THEN RAISE EXCEPTION 'Sharing Trip का Pickup आपके Active और Admin-authorized Service Area में होना चाहिए।'; END IF;
 IF lower(trim(p_pickup)) NOT LIKE '%'||lower(v_area.locality)||'%' THEN
  RAISE EXCEPTION 'Pickup address चुनी हुई Locality (%) से मेल नहीं खाता।',v_area.locality;
 END IF;
 SELECT v.seats INTO v_vehicle_seats FROM public.vehicles v
 WHERE v.id=p_vehicle_id AND v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
 IF p_total_seats>v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;
 INSERT INTO public.shared_taxi_trips(driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,fare_per_seat,status,
  pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id,
  pickup_service_area_id,pickup_district,pickup_locality)
 VALUES(auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,p_total_seats,p_total_seats,p_fare_per_seat,'scheduled',
  p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_pickup_place_id,p_drop_place_id,
  v_area.id,v_area.district,v_area.locality)
 RETURNING id INTO v_trip_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'sharing_trip_published','shared_taxi_trip',v_trip_id,
  jsonb_build_object('departure_at',p_departure_at,'total_seats',p_total_seats,'pickup_service_area_id',v_area.id,'pickup_district',v_area.district,'pickup_locality',v_area.locality));
 RETURN v_trip_id;
END; $function$;

REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) TO authenticated;

DROP FUNCTION IF EXISTS public.driver_list_my_sharing_trips();
CREATE FUNCTION public.driver_list_my_sharing_trips()
RETURNS TABLE(trip_id uuid,pickup text,drop_location text,departure_at timestamptz,total_seats integer,available_seats integer,fare_per_seat numeric,trip_status text,confirmed_bookings bigint,booked_seats bigint,pickup_district text,pickup_locality text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
 SELECT t.id,t.pickup,t.drop_location,t.departure_at,t.total_seats,t.available_seats,t.fare_per_seat,t.status,
  count(b.id) FILTER(WHERE b.status='confirmed'),coalesce(sum(b.seats_booked) FILTER(WHERE b.status='confirmed'),0),
  t.pickup_district,t.pickup_locality
 FROM public.shared_taxi_trips t
 LEFT JOIN public.shared_taxi_bookings b ON b.trip_id=t.id
 WHERE auth.uid() IS NOT NULL AND t.driver_id=auth.uid()
 GROUP BY t.id ORDER BY t.departure_at DESC;
$function$;
REVOKE ALL ON FUNCTION public.driver_list_my_sharing_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_sharing_trips() TO authenticated;

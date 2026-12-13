-- v302: Driver-defined outstation routes are not restricted to a preloaded locality whitelist.
-- Existing service-area terrain controls remain available for local taxi policy.
ALTER TABLE public.shared_taxi_trips
  ALTER COLUMN pickup_service_area_id DROP NOT NULL;

DROP FUNCTION IF EXISTS public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid);
CREATE FUNCTION public.create_sharing_trip(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_departure_at timestamptz,
  p_total_seats integer, p_total_route_fare numeric,
  p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_drop_latitude double precision, p_drop_longitude double precision,
  p_pickup_place_id text, p_drop_place_id text,
  p_pickup_service_area_id uuid DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_trip_id uuid;
  v_vehicle_seats integer;
  v_cutoff timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN
    RAISE EXCEPTION 'Pickup and drop are required';
  END IF;
  IF p_departure_at IS NULL OR p_departure_at < now() + interval '2 hours' THEN
    RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure';
  END IF;
  IF p_total_seats IS NULL OR p_total_seats <= 0 OR p_total_route_fare IS NULL OR p_total_route_fare <= 0 THEN
    RAISE EXCEPTION 'Total route fare and seat count must be positive';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id = auth.uid() AND d.verification_status = 'approved' AND d.online = true
  ) THEN RAISE EXCEPTION 'Only approved online drivers can publish sharing trips'; END IF;

  SELECT v.seats INTO v_vehicle_seats
  FROM public.vehicles v
  WHERE v.id = p_vehicle_id AND v.driver_id = auth.uid()
    AND v.active = true AND v.verification_status = 'approved'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF p_total_seats > v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;
  IF NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL
     OR p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL
     OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN
    RAISE EXCEPTION 'Select verified Google Maps pickup and destination places';
  END IF;

  v_cutoff := p_departure_at;
  INSERT INTO public.shared_taxi_trips(
    driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,
    fare_per_seat,status,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,
    pickup_place_id,drop_place_id,pickup_service_area_id,pickup_district,pickup_locality,
    total_route_fare,fare_cutoff_at,fare_locked_at,fare_locked_seats
  ) VALUES (
    auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,
    p_total_seats,p_total_seats,ROUND(p_total_route_fare/p_total_seats,2),'scheduled',
    p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,
    p_pickup_place_id,p_drop_place_id,NULL,NULL,NULL,
    ROUND(p_total_route_fare,2),v_cutoff,NULL,NULL
  ) RETURNING id INTO v_trip_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_trip_published','shared_taxi_trip',v_trip_id,
    jsonb_build_object('pickup',trim(p_pickup),'drop_location',trim(p_drop_location),
      'departure_at',p_departure_at,'total_seats',p_total_seats,
      'total_route_fare',ROUND(p_total_route_fare,2),'route_source','driver_google_places'));
  RETURN v_trip_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_published_driver_routes()
RETURNS TABLE(
  trip_id uuid,driver_id uuid,vehicle_id uuid,pickup text,drop_location text,
  departure_at timestamptz,total_seats integer,available_seats integer,
  total_route_fare numeric,fare_per_seat numeric,trip_status text,created_at timestamptz,
  pickup_latitude double precision,pickup_longitude double precision,
  drop_latitude double precision,drop_longitude double precision
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
BEGIN
  IF NOT (private.admin_has_permission('booking_management') OR private.admin_has_permission('fare_management')) THEN
    RAISE EXCEPTION 'Admin booking or fare permission required';
  END IF;
  RETURN QUERY
  SELECT t.id,t.driver_id,t.vehicle_id,t.pickup,t.drop_location,t.departure_at,
    t.total_seats,t.available_seats,t.total_route_fare,t.fare_per_seat,t.status,t.created_at,
    t.pickup_latitude,t.pickup_longitude,t.drop_latitude,t.drop_longitude
  FROM public.shared_taxi_trips t
  ORDER BY t.departure_at DESC LIMIT 500;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_list_published_driver_routes() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_published_driver_routes() TO authenticated;

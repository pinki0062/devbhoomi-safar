-- Driver-defined vehicle rates: outstation fare is route distance multiplied by
-- the vehicle's saved hill rate. Drivers cannot enter a trip's total fare.
ALTER TABLE public.vehicles
  ADD COLUMN IF NOT EXISTS plain_rate_per_km numeric(10,2),
  ADD COLUMN IF NOT EXISTS hill_rate_per_km numeric(10,2),
  ADD COLUMN IF NOT EXISTS waiting_rate_per_hour numeric(10,2) NOT NULL DEFAULT 0;
ALTER TABLE public.vehicles
  DROP CONSTRAINT IF EXISTS vehicles_plain_rate_per_km_positive,
  DROP CONSTRAINT IF EXISTS vehicles_hill_rate_per_km_positive,
  DROP CONSTRAINT IF EXISTS vehicles_waiting_rate_per_hour_nonnegative;
ALTER TABLE public.vehicles
  ADD CONSTRAINT vehicles_plain_rate_per_km_positive CHECK (plain_rate_per_km IS NULL OR plain_rate_per_km > 0),
  ADD CONSTRAINT vehicles_hill_rate_per_km_positive CHECK (hill_rate_per_km IS NULL OR hill_rate_per_km > 0),
  ADD CONSTRAINT vehicles_waiting_rate_per_hour_nonnegative CHECK (waiting_rate_per_hour >= 0);
COMMENT ON COLUMN public.vehicles.plain_rate_per_km IS 'Driver-defined per-kilometre rate for plain terrain, in INR.';
COMMENT ON COLUMN public.vehicles.hill_rate_per_km IS 'Driver-defined per-kilometre rate for hilly terrain, in INR.';
ALTER TABLE public.vehicles
  DROP CONSTRAINT IF EXISTS vehicles_waiting_rate_per_hour_nonnegative;
ALTER TABLE public.vehicles
  ADD CONSTRAINT vehicles_waiting_rate_per_hour_nonnegative
  CHECK (waiting_rate_per_hour >= 0);
COMMENT ON COLUMN public.vehicles.waiting_rate_per_hour IS
  'Driver-defined waiting charge per hour in INR.';

CREATE OR REPLACE FUNCTION public.create_sharing_trip(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_departure_at timestamptz,
  p_total_seats integer, p_distance_km numeric,
  p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_drop_latitude double precision, p_drop_longitude double precision,
  p_pickup_place_id text, p_drop_place_id text,
  p_pickup_service_area_id uuid DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_trip_id uuid; v_vehicle_seats integer; v_hill_rate numeric;
  v_total_route_fare numeric; v_cutoff timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN
    RAISE EXCEPTION 'Pickup and drop are required';
  END IF;
  IF p_departure_at IS NULL OR p_departure_at < now() + interval '2 hours' THEN
    RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure';
  END IF;
  IF p_total_seats IS NULL OR p_total_seats <= 0 OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
    RAISE EXCEPTION 'Valid route distance and seat count are required';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true) THEN
    RAISE EXCEPTION 'Only approved online drivers can publish sharing trips';
  END IF;
  SELECT v.seats,v.hill_rate_per_km INTO v_vehicle_seats,v_hill_rate
  FROM public.vehicles v
  WHERE v.id=p_vehicle_id AND v.driver_id=auth.uid()
    AND v.active=true AND v.verification_status='approved'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF p_total_seats > v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;
  IF v_hill_rate IS NULL OR v_hill_rate <= 0 THEN
    RAISE EXCEPTION 'पहले वाहन में पहाड़ी क्षेत्र की प्रति KM दर सेव करें।';
  END IF;
  IF NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL
     OR p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL
     OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN
    RAISE EXCEPTION 'Google Maps verified pickup and drop are required';
  END IF;
  v_total_route_fare := ROUND(p_distance_km * v_hill_rate,2);
  v_cutoff := p_departure_at;
  INSERT INTO public.shared_taxi_trips(
    driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,
    fare_per_seat,status,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,
    pickup_place_id,drop_place_id,pickup_service_area_id,pickup_district,pickup_locality,
    total_route_fare,fare_cutoff_at,fare_locked_at,fare_locked_seats
  ) VALUES (
    auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,
    p_total_seats,p_total_seats,ROUND(v_total_route_fare/p_total_seats,2),'scheduled',
    p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,
    p_pickup_place_id,p_drop_place_id,NULL,NULL,NULL,
    v_total_route_fare,v_cutoff,NULL,NULL
  ) RETURNING id INTO v_trip_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_trip_published','shared_taxi_trip',v_trip_id,
    jsonb_build_object('distance_km',p_distance_km,'hill_rate_per_km',v_hill_rate,
      'total_route_fare',v_total_route_fare,'fare_cutoff_at',v_cutoff,
      'fare_basis','vehicle_hill_rate_x_google_route_distance'));
  RETURN v_trip_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) TO authenticated;

-- v392: Match Personal Outstation bookings to Driver-declared routes.
CREATE OR REPLACE FUNCTION public.customer_quote_personal_outstation_route_fare(
 p_pickup_latitude double precision,p_pickup_longitude double precision,p_drop_latitude double precision,p_drop_longitude double precision,
 p_pickup text,p_vehicle_category text,p_distance_km numeric,p_scheduled_at timestamptz,p_terrain text DEFAULT 'auto'
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE v_area public.service_areas%ROWTYPE; v_driver record; v_terrain text;
BEGIN
 IF auth.uid() IS NULL AND coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
 OR nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_vehicle_category),'') IS NULL OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 OR p_scheduled_at IS NULL THEN
 RAISE EXCEPTION 'Valid pickup, drop, vehicle, schedule and verified route distance are required'; END IF;
 SELECT * INTO v_area FROM public.service_areas sa WHERE sa.active=true AND lower(p_pickup) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
 IF NOT FOUND OR lower(v_area.area_type) NOT IN ('plain','hilly','maidaani','pahadi') THEN RAISE EXCEPTION 'Pickup area terrain is not configured by Admin'; END IF;
 v_terrain:=CASE WHEN lower(v_area.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END;
 IF lower(coalesce(p_terrain,'auto')) NOT IN ('auto',v_terrain) THEN RAISE EXCEPTION 'Terrain must be determined by Admin pickup area'; END IF;
 SELECT r.id availability_id,v.id vehicle_id,dp.user_id driver_id,v.category,v.rto_fare_category,v.ac_type,
  round((6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))::numeric,2) pickup_deviation_km,
  round((6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2))))::numeric,2) drop_deviation_km,
  r.departure_at,r.distance_km declared_route_distance_km,r.route_duration_minutes,v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare
 INTO v_driver
 FROM public.driver_personal_outstation_routes r
 JOIN public.driver_profiles dp ON dp.user_id=r.driver_id
 JOIN public.vehicles v ON v.id=r.vehicle_id
 JOIN public.fare_rules fr ON fr.active=true AND fr.area_type=v_terrain
  AND lower(fr.vehicle_category)=CASE v.rto_fare_category
   WHEN 'sadharan' THEN CASE WHEN v.ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
   WHEN 'deluxe' THEN CASE WHEN v.ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END
   WHEN 'luxury' THEN 'luxury_non_ac' WHEN 'super_luxury' THEN 'super_luxury_non_ac' END AND fr.active_from<=now()
 WHERE r.active=true AND r.departure_at BETWEEN p_scheduled_at-interval '60 minutes' AND p_scheduled_at+interval '60 minutes'
  AND dp.verification_status='approved' AND dp.online=true AND v.active=true AND v.verification_status='approved' AND v.rc_capacity_verified=true
  AND lower(v.category)=lower(trim(p_vehicle_category)) AND v.rto_fare_category IS NOT NULL
  AND (6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))<=10
  AND (6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2))))<=10
 ORDER BY
  (6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))+
  (6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2)))) ASC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'इस Route और समय के लिए 10 km Pickup/Drop तथा ±60 मिनट की सीमा में कोई Approved Driver उपलब्ध नहीं है'; END IF;
 RETURN jsonb_build_object('availability_id',v_driver.availability_id,'vehicle_id',v_driver.vehicle_id,'driver_id',v_driver.driver_id,'vehicle_category',v_driver.category,
 'rto_fare_category',v_driver.rto_fare_category,'ac_type',v_driver.ac_type,'driver_distance_km',v_driver.pickup_deviation_km,
 'pickup_deviation_km',v_driver.pickup_deviation_km,'drop_deviation_km',v_driver.drop_deviation_km,'driver_departure_at',v_driver.departure_at,
 'driver_route_duration_minutes',v_driver.route_duration_minutes,'declared_route_distance_km',v_driver.declared_route_distance_km,'route_distance_km',p_distance_km,
 'rate_per_km',v_driver.rate_per_km,'terrain',v_driver.terrain,'base_fare',v_driver.base_fare,'total_fare',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),'quoted_at',now());
END $$;
REVOKE ALL ON FUNCTION public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamptz,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamptz,text) TO authenticated,service_role;
DO $$
DECLARE v_def text;
DECLARE v_old text := 'v_fare := public.customer_quote_nearest_driver_taxi_fare('||chr(10)||'      p_pickup_latitude,p_pickup_longitude,p_pickup,p_vehicle_category,p_distance_km,''auto'');';
DECLARE v_new text := 'IF p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN RAISE EXCEPTION ''Outstation Personal के लिए Drop GPS location जरूरी है''; END IF;'||chr(10)||
 '    v_fare := public.customer_quote_personal_outstation_route_fare('||chr(10)||
 '      p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_pickup,p_vehicle_category,p_distance_km,p_scheduled_at,''auto'');';
BEGIN
 SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure) INTO v_def;
 IF position('customer_quote_personal_outstation_route_fare' in v_def)=0 THEN
  v_def:=replace(v_def,v_old,v_new);
  IF position('customer_quote_personal_outstation_route_fare' in v_def)=0 THEN RAISE EXCEPTION 'Could not wire Personal Outstation route matching into booking creation'; END IF;
  EXECUTE v_def;
 END IF;
END $$;

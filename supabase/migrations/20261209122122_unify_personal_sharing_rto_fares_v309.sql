-- v309: Personal and Sharing outstation fares use Admin RTO fare_rules, never driver-entered rates.
-- This migration was applied to live Supabase project azxlgjqxhncamdykdzjn.
CREATE OR REPLACE FUNCTION public.customer_quote_nearest_driver_taxi_fare(
 p_pickup_latitude double precision,p_pickup_longitude double precision,p_pickup text,
 p_vehicle_category text,p_distance_km numeric,p_terrain text DEFAULT 'auto'
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp' AS $$
DECLARE v_area public.service_areas%ROWTYPE; v_driver record; v_terrain text;
BEGIN
 IF auth.uid() IS NULL AND COALESCE(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180
 OR NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_vehicle_category),'') IS NULL OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 THEN
  RAISE EXCEPTION 'Valid pickup, vehicle and verified route distance are required';
 END IF;
 IF lower(coalesce(p_terrain,'auto'))='auto' THEN
  SELECT * INTO v_area FROM public.service_areas sa WHERE sa.active=true AND lower(p_pickup) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND OR lower(v_area.area_type) NOT IN ('plain','hilly','maidaani','pahadi') THEN RAISE EXCEPTION 'Pickup area terrain is not configured by Admin'; END IF;
  v_terrain:=CASE WHEN lower(v_area.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END;
 ELSIF lower(p_terrain) IN ('hilly','plain') THEN v_terrain:=lower(p_terrain);
 ELSE RAISE EXCEPTION 'Terrain must be auto, hilly or plain'; END IF;
 SELECT v.id vehicle_id,dp.user_id driver_id,v.category,v.rto_fare_category,v.ac_type,
  round((6371*2*asin(sqrt(power(sin(radians(p.latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(p.latitude))*power(sin(radians(p.longitude-p_pickup_longitude)/2),2))))::numeric,2) driver_distance_km,
  v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,p.updated_at
 INTO v_driver
 FROM public.driver_live_presence p JOIN public.driver_profiles dp ON dp.user_id=p.driver_id JOIN public.vehicles v ON v.driver_id=dp.user_id
 JOIN public.fare_rules fr ON fr.active=true AND fr.area_type=v_terrain AND lower(fr.vehicle_category)=
   CASE v.rto_fare_category
    WHEN 'sadharan' THEN CASE WHEN v.ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
    WHEN 'deluxe' THEN CASE WHEN v.ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END
    WHEN 'luxury' THEN 'luxury_non_ac' WHEN 'super_luxury' THEN 'super_luxury_non_ac' END
  AND fr.active_from<=now()
 WHERE dp.verification_status='approved' AND dp.online=true AND v.active=true AND v.verification_status='approved'
 AND lower(v.category)=lower(trim(p_vehicle_category)) AND v.rto_fare_category IS NOT NULL AND p.updated_at>now()-interval '2 minutes'
 ORDER BY (6371*2*asin(sqrt(power(sin(radians(p.latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(p.latitude))*power(sin(radians(p.longitude-p_pickup_longitude)/2),2)))) ASC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'इस वाहन श्रेणी का नजदीकी approved driver उपलब्ध नहीं है या Admin ने RTO Fare Class तय नहीं की है'; END IF;
 RETURN jsonb_build_object('vehicle_id',v_driver.vehicle_id,'driver_id',v_driver.driver_id,'vehicle_category',v_driver.category,
 'rto_fare_category',v_driver.rto_fare_category,'ac_type',v_driver.ac_type,'driver_distance_km',v_driver.driver_distance_km,
 'route_distance_km',p_distance_km,'rate_per_km',v_driver.rate_per_km,'terrain',v_driver.terrain,'base_fare',v_driver.base_fare,
 'total_fare',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),
 'presence_updated_at',v_driver.updated_at,'quoted_at',now());
END; $$;
REVOKE ALL ON FUNCTION public.customer_quote_nearest_driver_taxi_fare(double precision,double precision,text,text,numeric,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_quote_nearest_driver_taxi_fare(double precision,double precision,text,text,numeric,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_sharing_trip(
 p_vehicle_id uuid,p_pickup text,p_drop_location text,p_departure_at timestamptz,p_total_seats integer,p_distance_km numeric,
 p_pickup_latitude double precision,p_pickup_longitude double precision,p_drop_latitude double precision,p_drop_longitude double precision,
 p_pickup_place_id text,p_drop_place_id text,p_pickup_service_area_id uuid DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $function$
DECLARE v_trip_id uuid; v_vehicle_seats integer; v_fare_key text; v_rate numeric; v_base numeric; v_min numeric; v_total_route_fare numeric; v_cutoff timestamptz;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN RAISE EXCEPTION 'Pickup and drop are required'; END IF;
 IF p_departure_at IS NULL OR p_departure_at<now()+interval '2 hours' THEN RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure'; END IF;
 IF p_total_seats IS NULL OR p_total_seats<=0 OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 THEN RAISE EXCEPTION 'Valid route distance and seat count are required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true) THEN RAISE EXCEPTION 'Only approved online drivers can publish sharing trips'; END IF;
 SELECT v.seats,CASE v.rto_fare_category WHEN 'sadharan' THEN CASE WHEN v.ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
  WHEN 'deluxe' THEN CASE WHEN v.ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END WHEN 'luxury' THEN 'luxury_non_ac' WHEN 'super_luxury' THEN 'super_luxury_non_ac' END
 INTO v_vehicle_seats,v_fare_key FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
 IF p_total_seats>v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;
 IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Admin must approve this vehicle RTO fare category first'; END IF;
 SELECT fr.per_km,fr.base_fare,fr.minimum_fare INTO v_rate,v_base,v_min FROM public.fare_rules fr
 WHERE fr.active=true AND fr.area_type='hilly' AND lower(fr.vehicle_category)=v_fare_key AND fr.active_from<=now()
 ORDER BY fr.active_from DESC,fr.created_at DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'Admin hill fare rate is not configured for this vehicle'; END IF;
 IF NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL OR p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN RAISE EXCEPTION 'Google Maps verified pickup and drop are required'; END IF;
 v_total_route_fare:=greatest(v_min,v_base+(p_distance_km*v_rate)); v_cutoff:=p_departure_at;
 INSERT INTO public.shared_taxi_trips(driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,fare_per_seat,status,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id,pickup_service_area_id,pickup_district,pickup_locality,total_route_fare,fare_cutoff_at,fare_locked_at,fare_locked_seats)
 VALUES(auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,p_total_seats,p_total_seats,round(v_total_route_fare/p_total_seats,2),'scheduled',p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_pickup_place_id,p_drop_place_id,NULL,NULL,NULL,v_total_route_fare,v_cutoff,NULL,NULL) RETURNING id INTO v_trip_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'sharing_trip_published','shared_taxi_trip',v_trip_id,
 jsonb_build_object('distance_km',p_distance_km,'rto_fare_category',v_fare_key,'hill_rate_per_km',v_rate,'base_fare',v_base,'total_route_fare',v_total_route_fare,'fare_cutoff_at',v_cutoff,'fare_basis','admin_rto_fare_rule_x_google_route_distance'));
 RETURN v_trip_id;
END; $function$;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) TO authenticated;

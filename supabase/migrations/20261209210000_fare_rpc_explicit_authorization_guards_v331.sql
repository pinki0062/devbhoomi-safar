BEGIN;
CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
 p_rule_id uuid,p_area_type text,p_vehicle_category text,p_base_fare numeric,
 p_minimum_fare numeric,p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,
 p_active_from timestamptz,p_active boolean
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
   RAISE EXCEPTION 'Fare management permission required';
 END IF;
 IF lower(trim(coalesce(p_vehicle_category,'')))='auto' THEN
   RAISE EXCEPTION 'Auto fare must be saved with the Auto slab fields in Admin Fare Management';
 END IF;
 RETURN public.admin_save_fare_rule_v2(
   p_rule_id,p_area_type,p_vehicle_category,p_base_fare,p_minimum_fare,
   p_per_km,p_waiting_rate,p_night_rate,0,0,0,p_active_from,p_active
 );
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
 p_rule_id uuid,p_area_type text,p_vehicle_category text,p_base_fare numeric,
 p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,
 p_active_from timestamptz,p_active boolean
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
   RAISE EXCEPTION 'Fare management permission required';
 END IF;
 RETURN public.admin_save_fare_rule(
   p_rule_id,p_area_type,p_vehicle_category,p_base_fare,0,
   p_per_km,p_waiting_rate,p_night_rate,p_active_from,p_active
 );
END;
$function$;

CREATE OR REPLACE FUNCTION public.quote_taxi_route_fare(p_pickup text,p_drop_location text,p_vehicle_category text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_pickup public.service_areas%ROWTYPE; v_drop public.service_areas%ROWTYPE; v_fare public.taxi_route_fares%ROWTYPE;
BEGIN
 IF auth.uid() IS NULL OR COALESCE(auth.jwt()->>'role','') NOT IN ('authenticated','service_role') THEN
   RAISE EXCEPTION 'Authenticated taxi quote required';
 END IF;
 IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN RAISE EXCEPTION 'Pickup and drop are required'; END IF;
 SELECT * INTO v_pickup FROM public.service_areas sa WHERE sa.active=true AND lower(p_pickup) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'Pickup locality is not configured'; END IF;
 SELECT * INTO v_drop FROM public.service_areas sa WHERE sa.active=true AND lower(p_drop_location) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'Drop locality is not configured for fixed route fare'; END IF;
 SELECT * INTO v_fare FROM public.taxi_route_fares f WHERE f.pickup_service_area_id=v_pickup.id AND f.drop_service_area_id=v_drop.id AND f.vehicle_category=lower(trim(p_vehicle_category)) AND f.active=true;
 IF NOT FOUND THEN RAISE EXCEPTION 'इस Pickup → Drop और Vehicle के लिए Admin ने Fixed Outstation Fare अभी सेट नहीं किया है।'; END IF;
 RETURN jsonb_build_object('total_fare',v_fare.fixed_fare,'fixed_route_fare',v_fare.fixed_fare,'fare_type','fixed_route','route_fare_id',v_fare.id,'pickup_locality',v_pickup.locality,'pickup_district',v_pickup.district,'drop_locality',v_drop.locality,'drop_district',v_drop.district,'vehicle_category',v_fare.vehicle_category,'distance_based',false);
END;
$function$;
REVOKE ALL ON FUNCTION public.quote_taxi_route_fare(text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.quote_taxi_route_fare(text,text,text) TO authenticated,service_role;
COMMIT;

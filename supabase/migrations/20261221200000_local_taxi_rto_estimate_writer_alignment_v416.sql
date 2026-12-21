-- v416: Align Local Car estimate RPC and trusted booking writer with RTO quote.
-- The customer preview and booking snapshot now use the same nearest approved
-- Driver RTO fare source. Scooty/Bike/Auto and Outstation Personal stay unchanged.

CREATE OR REPLACE FUNCTION public.customer_quote_nearest_local_taxi_driver_fare(
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_pickup text,
  p_vehicle_category text,
  p_distance_km numeric,
  p_terrain text DEFAULT 'auto'
)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $function$
  SELECT public.customer_quote_nearest_driver_taxi_fare(
    p_pickup_latitude,p_pickup_longitude,p_pickup,p_vehicle_category,p_distance_km,p_terrain
  );
$function$;

REVOKE ALL ON FUNCTION public.customer_quote_nearest_local_taxi_driver_fare(double precision,double precision,text,text,numeric,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_quote_nearest_local_taxi_driver_fare(double precision,double precision,text,text,numeric,text) TO authenticated;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef(
    'public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure
  ) INTO v_def;

  v_old := $old$ELSIF c IN ('sedan','suv_muv','max_bolero','seven_seater','innova_crysta') THEN f:=public.quote_local_ac_car_fare(c,a.area_type,p_distance_km,0,p_scheduled_at,0,0,0);$old$;
  v_new := $new$ELSIF c IN ('sedan','suv_muv','max_bolero','seven_seater','innova_crysta') THEN
  IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL THEN
    RAISE EXCEPTION 'Local Car booking के लिए Pickup GPS जरूरी है ताकि Driver RTO Fare Estimate निकले।';
  END IF;
  f:=public.customer_quote_nearest_driver_taxi_fare(
    p_pickup_latitude,p_pickup_longitude,p_pickup,
    CASE WHEN c='innova_crysta' THEN 'suv_muv' ELSE p_vehicle_category END,
    p_distance_km,'auto'
  );$new$;

  IF position(v_old in v_def)=0 THEN
    RAISE EXCEPTION 'Local Car booking writer anchor not found; v416 stopped safely';
  END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- v408: Persist the same nearest-Driver RTO estimate shown in the Local Taxi UI.
-- Scooter/Bike/Auto keep their separate Admin-managed fare rows.

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure)
    INTO v_def;
  v_old := $old$
 ELSE
  v_fare_category := CASE
   WHEN v_category IN ('sedan','suv_muv','max_bolero','seven_seater') THEN 'car'
   ELSE trim(p_vehicle_category)
  END;
  v_fare := public.quote_taxi_fare(v_fare_category,v_area.area_type,p_distance_km,0,p_scheduled_at,0,0,0);
 END IF;
$old$;
  v_new := $new$
 ELSE
  IF v_category IN ('scooter','bike','auto') THEN
    v_fare := public.quote_taxi_fare(v_category,v_area.area_type,p_distance_km,0,p_scheduled_at,0,0,0);
  ELSE
    IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL THEN
      RAISE EXCEPTION 'Local Car booking के लिए Pickup GPS जरूरी है ताकि Driver RTO Fare Estimate निकले।';
    END IF;
    v_fare := public.customer_quote_nearest_driver_taxi_fare(
      p_pickup_latitude,p_pickup_longitude,p_pickup,
      CASE WHEN v_category='innova_crysta' THEN 'suv_muv' ELSE p_vehicle_category END,
      p_distance_km,'auto'
    );
  END IF;
 END IF;
$new$;
  IF position(v_old in v_def)=0 THEN
    RAISE EXCEPTION 'Local server fare quote block not found; v408 stopped safely';
  END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

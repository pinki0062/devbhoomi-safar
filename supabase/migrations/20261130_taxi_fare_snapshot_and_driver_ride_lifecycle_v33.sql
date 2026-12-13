ALTER TABLE public.bookings ADD COLUMN IF NOT EXISTS fare_snapshot jsonb;
COMMENT ON COLUMN public.bookings.fare_snapshot IS 'Immutable fare quote breakdown captured when the taxi booking is created.';

CREATE OR REPLACE FUNCTION public.create_taxi_booking_with_quote(
 p_booking_type text, p_vehicle_category text, p_pickup text, p_drop_location text,
 p_scheduled_at timestamptz, p_distance_km numeric, p_distance_source text DEFAULT 'manual_provisional'
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_user uuid:=auth.uid(); v_area public.service_areas%ROWTYPE; v_fare jsonb; v_id uuid;
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_booking_type NOT IN ('local','outstation_personal') OR nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL OR p_scheduled_at IS NULL THEN RAISE EXCEPTION 'Invalid taxi booking details'; END IF;
 IF p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 THEN RAISE EXCEPTION 'Valid route distance is required'; END IF;
 SELECT * INTO v_area FROM public.service_areas sa WHERE sa.active=true AND lower(p_pickup) LIKE '%'||lower(sa.locality)||'%' ORDER BY length(sa.locality) DESC LIMIT 1;
 IF NOT FOUND OR v_area.area_type IS NULL THEN RAISE EXCEPTION 'Pickup locality is not configured with Hilly/Plain fare area by Admin'; END IF;
 IF lower(coalesce(p_vehicle_category,''))='auto' AND (p_booking_type<>'local' OR NOT v_area.local_auto_enabled) THEN RAISE EXCEPTION 'Auto service is not enabled for this pickup area'; END IF;
 v_fare:=public.quote_taxi_fare(p_vehicle_category,v_area.area_type,p_distance_km,0,p_scheduled_at,0,0,0);
 INSERT INTO public.bookings(customer_id,booking_type,vehicle_category,pickup,drop_location,scheduled_at,status,fare_quote,fare_snapshot)
 VALUES(v_user,p_booking_type,trim(p_vehicle_category),trim(p_pickup),trim(p_drop_location),p_scheduled_at,'pending',(v_fare->>'total_fare')::numeric,
        v_fare||jsonb_build_object('pickup_locality',v_area.locality,'district',v_area.district,'distance_source',coalesce(p_distance_source,'manual_provisional'),'quote_created_at',now())) RETURNING id INTO v_id;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(v_id,v_user,'booking_created',jsonb_build_object('fare_snapshot',v_fare,'distance_source',p_distance_source));
 RETURN v_id;
END;$function$;
REVOKE ALL ON FUNCTION public.create_taxi_booking_with_quote(text,text,text,text,timestamptz,numeric,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_taxi_booking_with_quote(text,text,text,text,timestamptz,numeric,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_update_taxi_booking_status(p_booking_id uuid,p_new_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_old text;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_new_status NOT IN ('driver_arriving','ongoing','completed') THEN RAISE EXCEPTION 'Invalid ride status'; END IF;
 SELECT status INTO v_old FROM public.bookings WHERE id=p_booking_id AND driver_id=auth.uid() FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned ride not found'; END IF;
 IF NOT ((v_old='accepted' AND p_new_status='driver_arriving') OR (v_old='driver_arriving' AND p_new_status='ongoing') OR (v_old='ongoing' AND p_new_status='completed')) THEN RAISE EXCEPTION 'Invalid ride status transition'; END IF;
 UPDATE public.bookings SET status=p_new_status WHERE id=p_booking_id;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(p_booking_id,auth.uid(),p_new_status,jsonb_build_object('from',v_old,'to',p_new_status));
 RETURN true;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_update_taxi_booking_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_update_taxi_booking_status(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_list_my_active_taxi_rides()
RETURNS SETOF public.bookings LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 RETURN QUERY SELECT b.* FROM public.bookings b WHERE b.driver_id=auth.uid() AND b.status IN ('accepted','driver_arriving','ongoing') ORDER BY b.scheduled_at ASC;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_list_my_active_taxi_rides() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_active_taxi_rides() TO authenticated;

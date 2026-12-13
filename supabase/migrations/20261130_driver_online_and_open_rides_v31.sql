CREATE OR REPLACE FUNCTION public.driver_set_online(p_online boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved') THEN
   RAISE EXCEPTION 'Driver approval is required before going online';
 END IF;
 IF p_online AND NOT EXISTS (SELECT 1 FROM public.vehicles WHERE driver_id=auth.uid() AND active=true) THEN
   RAISE EXCEPTION 'At least one active approved vehicle is required';
 END IF;
 UPDATE public.driver_profiles SET online=coalesce(p_online,false) WHERE user_id=auth.uid();
 RETURN true;
END;$function$;
CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS (SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved' AND online=true) THEN
   RAISE EXCEPTION 'Only approved online drivers can view open rides';
 END IF;
 RETURN QUERY SELECT b.* FROM public.bookings b WHERE b.status='pending' AND b.driver_id IS NULL
 AND EXISTS (SELECT 1 FROM public.vehicles v WHERE v.driver_id=auth.uid() AND v.active=true
   AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category)))
 ORDER BY b.scheduled_at ASC LIMIT 100;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_set_online(boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.driver_list_open_taxi_bookings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_online(boolean),public.driver_list_open_taxi_bookings() TO authenticated;

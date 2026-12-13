-- Only show pending taxi bookings whose pickup locality matches an active service area
-- selected/assigned to the authenticated approved online driver.
CREATE OR REPLACE FUNCTION public.driver_set_online(p_online boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_user uuid:=auth.uid();
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user AND verification_status='approved') THEN
   RAISE EXCEPTION 'Driver approval is required before going online';
 END IF;
 IF p_online AND NOT EXISTS(SELECT 1 FROM public.vehicles WHERE driver_id=v_user AND active=true AND verification_status='approved') THEN
   RAISE EXCEPTION 'At least one active approved vehicle is required';
 END IF;
 IF p_online AND NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_user AND cardinality(coalesce(dp.service_areas,array[]::uuid[]))>0) THEN
   RAISE EXCEPTION 'Online होने से पहले कम-से-कम एक Service Area चुनें या Admin से आवंटित करवाएँ।';
 END IF;
 UPDATE public.driver_profiles SET online=coalesce(p_online,false) WHERE user_id=v_user;
 RETURN true;
END;$function$;

CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved' AND online=true) THEN
   RAISE EXCEPTION 'Only approved online drivers can view open rides';
 END IF;
 RETURN QUERY SELECT b.* FROM public.bookings b
 WHERE b.status='pending' AND b.driver_id IS NULL
 AND EXISTS(SELECT 1 FROM public.vehicles v WHERE v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved'
   AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category)))
 AND EXISTS(SELECT 1 FROM public.driver_profiles dp
   CROSS JOIN LATERAL unnest(coalesce(dp.service_areas,array[]::uuid[])) assigned(area_id)
   JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
   WHERE dp.user_id=auth.uid() AND lower(coalesce(b.pickup,'')) LIKE '%'||lower(sa.locality)||'%')
 ORDER BY b.scheduled_at ASC LIMIT 100;
END;$function$;

CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_driver_id uuid:=auth.uid(); v_category text; v_pickup text; v_vehicle_id uuid;
BEGIN
 IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true
   AND cardinality(coalesce(dp.service_areas,array[]::uuid[]))>0) THEN
   RAISE EXCEPTION 'Approved online driver with at least one service area is required';
 END IF;
 SELECT b.vehicle_category,b.pickup INTO v_category,v_pickup FROM public.bookings b
 WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp
   CROSS JOIN LATERAL unnest(coalesce(dp.service_areas,array[]::uuid[])) assigned(area_id)
   JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
   WHERE dp.user_id=v_driver_id AND lower(coalesce(v_pickup,'')) LIKE '%'||lower(sa.locality)||'%') THEN
   RAISE EXCEPTION 'यह बुकिंग आपके निर्धारित Service Area में नहीं है।';
 END IF;
 SELECT v.id INTO v_vehicle_id FROM public.vehicles v WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
   AND (v_category IS NULL OR lower(v.category)=lower(v_category)) ORDER BY v.created_at ASC LIMIT 1;
 IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
 WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true));
 RETURN true;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_set_online(boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_online(boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_list_open_taxi_bookings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_open_taxi_bookings() TO authenticated;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;

-- Keep Admin allocations separate from Driver preferences; Admin allocations take precedence.
ALTER TABLE public.driver_profiles ADD COLUMN IF NOT EXISTS admin_service_areas uuid[] NOT NULL DEFAULT '{}'::uuid[];

CREATE OR REPLACE FUNCTION public.driver_set_my_service_areas(p_area_ids uuid[])
RETURNS uuid[] LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $function$
DECLARE v_user_id uuid:=auth.uid(); v_count integer;
BEGIN
 IF v_user_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user_id) THEN RAISE EXCEPTION 'पहले Driver Registration पूरा करें।'; END IF;
 IF p_area_ids IS NULL THEN p_area_ids:=array[]::uuid[]; END IF;
 SELECT count(DISTINCT x) INTO v_count FROM unnest(p_area_ids) x;
 IF v_count<>cardinality(p_area_ids) THEN RAISE EXCEPTION 'एक ही क्षेत्र दो बार चुना गया है।'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(p_area_ids) x LEFT JOIN public.service_areas a ON a.id=x AND a.active=true WHERE a.id IS NULL) THEN
   RAISE EXCEPTION 'चुना गया कोई क्षेत्र उपलब्ध नहीं है।';
 END IF;
 IF EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_user_id AND cardinality(dp.admin_service_areas)>0
   AND NOT (coalesce(p_area_ids,array[]::uuid[]) <@ dp.admin_service_areas)) THEN
   RAISE EXCEPTION 'Admin द्वारा आवंटित क्षेत्रों के बाहर का क्षेत्र नहीं चुन सकते।';
 END IF;
 UPDATE public.driver_profiles SET service_areas=p_area_ids,online=false WHERE user_id=v_user_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(v_user_id,'driver_service_areas_updated','driver',v_user_id,jsonb_build_object('area_ids',p_area_ids));
 RETURN p_area_ids;
END;$function$;

CREATE OR REPLACE FUNCTION public.admin_assign_driver_service_areas(p_driver_id uuid,p_area_ids uuid[])
RETURNS uuid[] LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $function$
DECLARE v_count integer;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN RAISE EXCEPTION 'Service area management permission required'; END IF;
 IF p_driver_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=p_driver_id) THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
 IF p_area_ids IS NULL THEN p_area_ids:=array[]::uuid[]; END IF;
 SELECT count(DISTINCT x) INTO v_count FROM unnest(p_area_ids) x;
 IF v_count<>cardinality(p_area_ids) THEN RAISE EXCEPTION 'Duplicate service area IDs'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(p_area_ids) x LEFT JOIN public.service_areas a ON a.id=x AND a.active=true WHERE a.id IS NULL) THEN
   RAISE EXCEPTION 'One or more selected service areas are inactive or missing';
 END IF;
 UPDATE public.driver_profiles SET admin_service_areas=p_area_ids,
   service_areas=CASE WHEN cardinality(p_area_ids)>0 THEN
     ARRAY(SELECT unnest(coalesce(service_areas,array[]::uuid[])) INTERSECT SELECT unnest(p_area_ids))
     ELSE service_areas END, online=false WHERE user_id=p_driver_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'admin_assigned_driver_service_areas','driver',p_driver_id,jsonb_build_object('admin_area_ids',p_area_ids));
 RETURN p_area_ids;
END;$function$;

CREATE OR REPLACE FUNCTION public.driver_set_online(p_online boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_user uuid:=auth.uid();
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user AND verification_status='approved') THEN RAISE EXCEPTION 'Driver approval is required before going online'; END IF;
 IF p_online AND NOT EXISTS(SELECT 1 FROM public.vehicles WHERE driver_id=v_user AND active=true AND verification_status='approved') THEN RAISE EXCEPTION 'At least one active approved vehicle is required'; END IF;
 IF p_online AND NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_user AND cardinality(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END)>0) THEN
   RAISE EXCEPTION 'Online होने से पहले Service Area चुनें या Admin से आवंटित करवाएँ।';
 END IF;
 UPDATE public.driver_profiles SET online=coalesce(p_online,false) WHERE user_id=v_user;
 RETURN true;
END;$function$;

CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved' AND online=true) THEN RAISE EXCEPTION 'Only approved online drivers can view open rides'; END IF;
 RETURN QUERY SELECT b.* FROM public.bookings b WHERE b.status='pending' AND b.driver_id IS NULL
 AND EXISTS(SELECT 1 FROM public.vehicles v WHERE v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved'
   AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category)))
 AND EXISTS(SELECT 1 FROM public.driver_profiles dp
   CROSS JOIN LATERAL unnest(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END) assigned(area_id)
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
   AND cardinality(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END)>0) THEN
   RAISE EXCEPTION 'Approved online driver with an assigned service area is required';
 END IF;
 SELECT b.vehicle_category,b.pickup INTO v_category,v_pickup FROM public.bookings b WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp
   CROSS JOIN LATERAL unnest(CASE WHEN cardinality(dp.admin_service_areas)>0 THEN dp.admin_service_areas ELSE dp.service_areas END) assigned(area_id)
   JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
   WHERE dp.user_id=v_driver_id AND lower(coalesce(v_pickup,'')) LIKE '%'||lower(sa.locality)||'%') THEN
   RAISE EXCEPTION 'यह बुकिंग आपके Admin द्वारा निर्धारित Service Area में नहीं है।';
 END IF;
 SELECT v.id INTO v_vehicle_id FROM public.vehicles v WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
   AND (v_category IS NULL OR lower(v.category)=lower(v_category)) ORDER BY v.created_at ASC LIMIT 1;
 IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted' WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true));
 RETURN true;
END;$function$;
REVOKE ALL ON FUNCTION public.driver_set_online(boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_online(boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_list_open_taxi_bookings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_open_taxi_bookings() TO authenticated;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_set_my_service_areas(uuid[]) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_my_service_areas(uuid[]) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_assign_driver_service_areas(uuid,uuid[]) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_assign_driver_service_areas(uuid,uuid[]) TO authenticated;

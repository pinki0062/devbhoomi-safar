CREATE OR REPLACE FUNCTION public.admin_set_driver_status(p_driver_id uuid,p_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $function$
DECLARE v_old_status text;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN RAISE EXCEPTION 'Invalid driver or status'; END IF;
 SELECT verification_status INTO v_old_status FROM public.driver_profiles WHERE user_id=p_driver_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
 UPDATE public.driver_profiles SET verification_status=p_status,online=false WHERE user_id=p_driver_id;
 UPDATE public.vehicles SET active=(p_status='approved') WHERE driver_id=p_driver_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,jsonb_build_object('old_status',v_old_status,'new_status',p_status,'vehicle_activation_synced',true));
 RETURN true;
END;$function$;
REVOKE ALL ON FUNCTION public.admin_set_driver_status(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text) TO authenticated;

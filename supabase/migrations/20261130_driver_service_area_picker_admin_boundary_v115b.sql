CREATE OR REPLACE FUNCTION public.driver_list_available_service_areas()
RETURNS TABLE(id uuid,district text,locality text,local_auto_enabled boolean,area_type text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_user uuid:=auth.uid();
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user) THEN RAISE EXCEPTION 'पहले Driver Registration पूरा करें।'; END IF;
 RETURN QUERY SELECT a.id,a.district,a.locality,a.local_auto_enabled,a.area_type
 FROM public.service_areas a JOIN public.driver_profiles dp ON dp.user_id=v_user
 WHERE a.active=true AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR a.id=ANY(dp.admin_service_areas))
 ORDER BY a.district,a.locality;
END; $function$;
REVOKE ALL ON FUNCTION public.driver_list_available_service_areas() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_list_available_service_areas() TO authenticated;

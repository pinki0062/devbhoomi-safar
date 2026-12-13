-- Adds Admin-managed terrain classification for service-area fare lookup.
ALTER TABLE public.service_areas ADD COLUMN IF NOT EXISTS area_type text;
ALTER TABLE public.service_areas DROP CONSTRAINT IF EXISTS service_areas_area_type_check;
ALTER TABLE public.service_areas ADD CONSTRAINT service_areas_area_type_check
  CHECK (area_type IS NULL OR area_type IN ('hilly','plain'));
COMMENT ON COLUMN public.service_areas.area_type IS
  'Admin-maintained terrain classification used to select taxi fare rules; NULL means not configured.';

CREATE OR REPLACE FUNCTION public.admin_save_service_area(
  p_area_id uuid, p_district text, p_locality text,
  p_local_auto_enabled boolean, p_active boolean, p_area_type text DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $function$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
   RAISE EXCEPTION 'Service area management permission required';
 END IF;
 IF nullif(trim(p_district),'') IS NULL OR nullif(trim(p_locality),'') IS NULL THEN
   RAISE EXCEPTION 'District and locality are required';
 END IF;
 IF p_area_type IS NOT NULL AND p_area_type NOT IN ('hilly','plain') THEN
   RAISE EXCEPTION 'Area type must be hilly or plain';
 END IF;
 IF p_area_id IS NULL THEN
  INSERT INTO public.service_areas(district,locality,local_auto_enabled,active,area_type)
  VALUES(trim(p_district),trim(p_locality),coalesce(p_local_auto_enabled,false),coalesce(p_active,true),p_area_type)
  ON CONFLICT(district,locality) DO UPDATE SET local_auto_enabled=EXCLUDED.local_auto_enabled,
    active=EXCLUDED.active,area_type=EXCLUDED.area_type RETURNING id INTO v_id;
 ELSE
  UPDATE public.service_areas SET district=trim(p_district),locality=trim(p_locality),
    local_auto_enabled=coalesce(p_local_auto_enabled,false),active=coalesce(p_active,true),area_type=p_area_type
  WHERE id=p_area_id RETURNING id INTO v_id;
  IF v_id IS NULL THEN RAISE EXCEPTION 'Service area not found'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'service_area_saved','service_area',v_id,
   jsonb_build_object('district',p_district,'locality',p_locality,'local_auto_enabled',p_local_auto_enabled,'active',p_active,'area_type',p_area_type));
 RETURN v_id;
END;$function$;
DROP FUNCTION IF EXISTS public.admin_save_service_area(uuid,text,text,boolean,boolean);
REVOKE ALL ON FUNCTION public.admin_save_service_area(uuid,text,text,boolean,boolean,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_service_area(uuid,text,text,boolean,boolean,text) TO authenticated;

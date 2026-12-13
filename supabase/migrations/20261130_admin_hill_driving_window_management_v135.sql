-- Devbhoomi Safar v135: Admin-controlled per-locality hill driving windows.
-- Applied to the connected Supabase project during this work.
-- Plain areas clear hill-only time limits. Hilly areas may remain unconfigured;
-- existing database booking/trip triggers reject service until both times are set.

CREATE OR REPLACE FUNCTION public.admin_set_hill_driving_window(
  p_service_area_id uuid,
  p_area_type text,
  p_morning_start_time time without time zone DEFAULT NULL,
  p_night_close_time time without time zone DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_area public.service_areas%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
    RAISE EXCEPTION 'Service area management permission required';
  END IF;

  IF p_service_area_id IS NULL OR p_area_type NOT IN ('hilly','plain') THEN
    RAISE EXCEPTION 'Invalid service area or terrain type';
  END IF;

  IF p_area_type = 'plain' THEN
    p_morning_start_time := NULL;
    p_night_close_time := NULL;
  ELSIF (p_morning_start_time IS NULL) <> (p_night_close_time IS NULL) THEN
    RAISE EXCEPTION 'Morning start and night close must both be set, or both left blank';
  ELSIF p_morning_start_time IS NOT NULL AND p_morning_start_time >= p_night_close_time THEN
    RAISE EXCEPTION 'Morning start time must be earlier than night close time';
  END IF;

  SELECT * INTO v_area
  FROM public.service_areas
  WHERE id = p_service_area_id AND active = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active service area not found';
  END IF;

  UPDATE public.service_areas
  SET area_type = p_area_type,
      morning_start_time = p_morning_start_time,
      night_close_time = p_night_close_time
  WHERE id = p_service_area_id;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (
    auth.uid(),
    'hill_driving_window_updated',
    'service_area',
    p_service_area_id,
    jsonb_build_object(
      'district', v_area.district,
      'locality', v_area.locality,
      'old_area_type', v_area.area_type,
      'new_area_type', p_area_type,
      'old_morning_start_time', v_area.morning_start_time,
      'new_morning_start_time', p_morning_start_time,
      'old_night_close_time', v_area.night_close_time,
      'new_night_close_time', p_night_close_time
    )
  );

  RETURN p_service_area_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_set_hill_driving_window(uuid,text,time without time zone,time without time zone) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_hill_driving_window(uuid,text,time without time zone,time without time zone) FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_set_hill_driving_window(uuid,text,time without time zone,time without time zone) TO authenticated;

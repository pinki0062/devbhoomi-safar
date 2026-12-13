CREATE OR REPLACE FUNCTION public.admin_set_driver_status(p_driver_id uuid, p_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_old_status text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid driver or status';
  END IF;
  SELECT verification_status INTO v_old_status
  FROM public.driver_profiles WHERE user_id=p_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
  UPDATE public.driver_profiles SET verification_status=p_status WHERE user_id=p_driver_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_status(p_hotel_id uuid, p_status text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_old_status text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required';
  END IF;
  IF p_hotel_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid hotel or status';
  END IF;
  SELECT approval_status INTO v_old_status
  FROM public.hotels WHERE id=p_hotel_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Hotel not found'; END IF;
  UPDATE public.hotels SET approval_status=p_status WHERE id=p_hotel_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'hotel_status_updated','hotel',p_hotel_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status));
  RETURN true;
END;
$$;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.hotel_owner_confirm_booking(uuid)'::regprocedure) INTO v_def;
  v_def := replace(v_def,
    'AND NOT public.is_active_devboomi_admin()',
    'AND NOT private.admin_has_permission(''booking_management'')');
  EXECUTE v_def;

  SELECT pg_get_functiondef('public.hotel_owner_reject_booking(uuid)'::regprocedure) INTO v_def;
  v_def := replace(v_def,
    'AND NOT public.is_active_devboomi_admin()',
    'AND NOT private.admin_has_permission(''booking_management'')');
  EXECUTE v_def;
END $$;

REVOKE ALL ON FUNCTION public.admin_set_driver_status(uuid,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_hotel_status(uuid,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.hotel_owner_confirm_booking(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.hotel_owner_reject_booking(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hotel_owner_confirm_booking(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.hotel_owner_reject_booking(uuid) TO authenticated;

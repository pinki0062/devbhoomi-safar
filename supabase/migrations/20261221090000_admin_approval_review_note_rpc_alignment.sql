-- Align Admin approval RPC signatures with the current app client.
-- Source-only migration. Do not apply to any live database without explicit approval.

CREATE OR REPLACE FUNCTION public.admin_set_driver_status(
  p_driver_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_old_status text;
  v_note text := nullif(btrim(coalesce(p_review_note, '')), '');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid driver or status';
  END IF;
  IF p_status IN ('rejected','suspended') AND v_note IS NULL THEN
    RAISE EXCEPTION 'A review note is required for rejected or suspended drivers';
  END IF;

  SELECT verification_status INTO v_old_status
  FROM public.driver_profiles WHERE user_id = p_driver_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;

  UPDATE public.driver_profiles
  SET verification_status = p_status
  WHERE user_id = p_driver_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,'review_note',v_note));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_hotel_status(
  p_hotel_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_old_status text;
  v_note text := nullif(btrim(coalesce(p_review_note, '')), '');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('hotel_verification') THEN
    RAISE EXCEPTION 'Hotel verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_hotel_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN
    RAISE EXCEPTION 'Invalid hotel or status';
  END IF;
  IF p_status IN ('rejected','suspended') AND v_note IS NULL THEN
    RAISE EXCEPTION 'A review note is required for rejected or suspended hotels';
  END IF;

  SELECT approval_status INTO v_old_status
  FROM public.hotels WHERE id = p_hotel_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Hotel not found'; END IF;

  UPDATE public.hotels
  SET approval_status = p_status
  WHERE id = p_hotel_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'hotel_status_updated','hotel',p_hotel_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,'review_note',v_note));
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_driver_status(uuid,text,text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_set_hotel_status(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_hotel_status(uuid,text,text) TO authenticated;

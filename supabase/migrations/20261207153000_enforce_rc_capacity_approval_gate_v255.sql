-- v255 safety gate: prevent any generic vehicle-approval RPC from bypassing
-- the RC document approval + Admin-confirmed passenger-capacity workflow.
-- Apply only after reviewing against the target Supabase schema.
CREATE OR REPLACE FUNCTION public.admin_review_driver_vehicle(
  p_vehicle_id uuid,
  p_status text,
  p_review_note text DEFAULT NULL::text
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
  v_driver_id uuid;
  v_note text := NULLIF(trim(p_review_note),'');
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_vehicle_id IS NULL OR p_status NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Invalid vehicle or status';
  END IF;
  IF p_status = 'approved' THEN
    RAISE EXCEPTION 'Vehicle approval must use admin_verify_driver_vehicle_rc_capacity after RC document approval';
  END IF;
  IF v_note IS NULL THEN
    RAISE EXCEPTION 'Vehicle rejection reason is required';
  END IF;

  UPDATE public.vehicles
  SET verification_status='rejected', active=false, review_note=v_note
  WHERE id=p_vehicle_id AND verification_status='pending'
  RETURNING driver_id INTO v_driver_id;
  IF v_driver_id IS NULL THEN
    RAISE EXCEPTION 'Pending driver vehicle not found';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.vehicles
    WHERE driver_id=v_driver_id AND active=true AND verification_status='approved'
  ) THEN
    UPDATE public.driver_profiles SET online=false WHERE user_id=v_driver_id;
  END IF;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_vehicle_rejected','vehicle',p_vehicle_id,
    jsonb_build_object('driver_id',v_driver_id,'verification_status','rejected','review_note',v_note));
  INSERT INTO public.notifications(user_id,title,body)
  VALUES(v_driver_id,'Vehicle rejected | वाहन अस्वीकृत',
    'Your vehicle was rejected. Please submit corrected details. Reason: '||v_note||' | कारण: '||v_note);
  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_review_driver_vehicle(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_vehicle(uuid,text,text) TO authenticated;

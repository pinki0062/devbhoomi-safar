-- v253: Admin verifies the passenger capacity against the uploaded RC.
-- Safe to apply only after reviewing this migration in the target Supabase project.
ALTER TABLE public.vehicles
  ADD COLUMN IF NOT EXISTS rc_passenger_capacity integer,
  ADD COLUMN IF NOT EXISTS rc_capacity_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS rc_capacity_verified_by uuid,
  ADD COLUMN IF NOT EXISTS rc_capacity_verified_at timestamptz;

ALTER TABLE public.vehicles DROP CONSTRAINT IF EXISTS vehicles_rc_passenger_capacity_check;
ALTER TABLE public.vehicles ADD CONSTRAINT vehicles_rc_passenger_capacity_check
  CHECK (rc_passenger_capacity IS NULL OR rc_passenger_capacity BETWEEN 1 AND 20);

CREATE OR REPLACE FUNCTION public.admin_verify_driver_vehicle_rc_capacity(
  p_vehicle_id uuid, p_passenger_capacity integer
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_driver_id uuid; v_status text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required';
  END IF;
  IF p_vehicle_id IS NULL OR p_passenger_capacity IS NULL OR p_passenger_capacity NOT BETWEEN 1 AND 20 THEN
    RAISE EXCEPTION 'Invalid RC passenger capacity';
  END IF;
  SELECT driver_id, verification_status INTO v_driver_id, v_status
  FROM public.vehicles WHERE id=p_vehicle_id FOR UPDATE;
  IF v_driver_id IS NULL OR v_status <> 'pending' THEN
    RAISE EXCEPTION 'Pending vehicle not found';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_documents d
    WHERE d.driver_id=v_driver_id AND d.document_type='rc' AND d.review_status='approved'
  ) THEN
    RAISE EXCEPTION 'RC document must be approved before capacity verification';
  END IF;
  UPDATE public.vehicles SET
    seats=p_passenger_capacity,
    rc_passenger_capacity=p_passenger_capacity,
    rc_capacity_verified=true,
    rc_capacity_verified_by=auth.uid(),
    rc_capacity_verified_at=now(),
    verification_status='approved', active=true, review_note=NULL
  WHERE id=p_vehicle_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_vehicle_rc_capacity_verified','vehicle',p_vehicle_id,
    jsonb_build_object('driver_id',v_driver_id,'rc_passenger_capacity',p_passenger_capacity,'source','approved_rc_document'));
  INSERT INTO public.notifications(user_id,title,body)
  VALUES(v_driver_id,'Vehicle RC capacity verified | RC क्षमता सत्यापित',
    'Your vehicle RC passenger capacity was verified and the vehicle approved. | आपकी गाड़ी की RC Passenger Capacity सत्यापित करके वाहन स्वीकृत कर दिया गया है।');
  RETURN true;
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_verify_driver_vehicle_rc_capacity(uuid,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_verify_driver_vehicle_rc_capacity(uuid,integer) TO authenticated;

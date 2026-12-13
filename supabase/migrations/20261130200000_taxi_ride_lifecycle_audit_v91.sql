-- Add an explicit audit record for every authenticated driver ride transition.
-- Existing booking row lock, ownership check, transition validation, booking_events,
-- and booking status notification trigger are preserved.
CREATE OR REPLACE FUNCTION public.driver_update_taxi_booking_status(p_booking_id uuid, p_new_status text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_old text;
  v_driver_id uuid:=auth.uid();
  v_customer_id uuid;
BEGIN
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_new_status NOT IN ('driver_arriving','ongoing','completed') THEN
    RAISE EXCEPTION 'Invalid ride status';
  END IF;
  SELECT status,customer_id INTO v_old,v_customer_id
  FROM public.bookings
  WHERE id=p_booking_id AND driver_id=v_driver_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Assigned ride not found'; END IF;
  IF NOT ((v_old='accepted' AND p_new_status='driver_arriving')
       OR (v_old='driver_arriving' AND p_new_status='ongoing')
       OR (v_old='ongoing' AND p_new_status='completed')) THEN
    RAISE EXCEPTION 'Invalid ride status transition';
  END IF;
  UPDATE public.bookings SET status=p_new_status WHERE id=p_booking_id;
  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
  VALUES(p_booking_id,v_driver_id,p_new_status,jsonb_build_object('from',v_old,'to',p_new_status));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver_id,'taxi_ride_status_changed','booking',p_booking_id,
    jsonb_build_object('customer_id',v_customer_id,'from_status',v_old,'to_status',p_new_status));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_update_taxi_booking_status(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_update_taxi_booking_status(uuid,text) TO authenticated;

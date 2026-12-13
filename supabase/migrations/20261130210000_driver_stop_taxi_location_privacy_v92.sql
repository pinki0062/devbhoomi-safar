CREATE OR REPLACE FUNCTION public.driver_stop_taxi_location_sharing(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_driver_id uuid:=auth.uid();
BEGIN
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_booking_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.bookings b
    WHERE b.id=p_booking_id AND b.driver_id=v_driver_id
  ) THEN
    RAISE EXCEPTION 'You can stop location sharing only for your assigned ride';
  END IF;
  DELETE FROM public.taxi_driver_locations
  WHERE booking_id=p_booking_id AND driver_id=v_driver_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver_id,'taxi_location_sharing_stopped','booking',p_booking_id,
    jsonb_build_object('location_row_deleted',true,'stopped_at',now()));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_stop_taxi_location_sharing(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_stop_taxi_location_sharing(uuid) TO authenticated;

-- v387: expire stale unassigned taxi requests before driver dispatch.
CREATE OR REPLACE FUNCTION public.expire_stale_unassigned_taxi_bookings()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_count integer;
BEGIN
  WITH expired AS (
    UPDATE public.bookings b
       SET status='cancelled'
     WHERE b.status='pending'
       AND b.driver_id IS NULL
       AND b.scheduled_at < now() - interval '5 minutes'
    RETURNING b.id,b.customer_id,b.booking_type,b.scheduled_at
  ), events AS (
    INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
    SELECT id,NULL,'expired_unassigned',
      jsonb_build_object('reason','scheduled_time_passed','scheduled_at',scheduled_at,
                         'booking_type',booking_type,'system_expiry',true)
    FROM expired
    RETURNING booking_id
  )
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  SELECT NULL,'taxi_booking_auto_expired','booking',e.id,
    jsonb_build_object('reason','scheduled_time_passed','system_expiry',true)
  FROM expired e;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.expire_stale_unassigned_taxi_bookings() FROM PUBLIC,anon,authenticated;

DO $$
DECLARE v_def text; v_pos integer; v_insert text := E'  PERFORM public.expire_stale_unassigned_taxi_bookings();\n';
BEGIN
  SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO v_def;
  IF position('expire_stale_unassigned_taxi_bookings' in v_def)=0 THEN
    v_pos := position(E'BEGIN\n' in v_def)+6;
    v_def := left(v_def,v_pos-1)||v_insert||substr(v_def,v_pos);
  END IF;
  v_def := replace(v_def,' STABLE SECURITY DEFINER',' VOLATILE SECURITY DEFINER');
  EXECUTE v_def;
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  IF position('expire_stale_unassigned_taxi_bookings' in v_def)=0 THEN
    v_pos := position(E'BEGIN\n' in v_def)+6;
    v_def := left(v_def,v_pos-1)||v_insert||substr(v_def,v_pos);
  END IF;
  EXECUTE v_def;
END $$;

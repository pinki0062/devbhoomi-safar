-- v435: Use the selected vehicle/operator guard for Taxi acceptance.
-- The global driver document helper requires driver-owned vehicles and therefore
-- incorrectly rejects a replacement driver who is authorized for someone else's vehicle.
-- Branch-only. Do NOT apply to Live Supabase without explicit user approval.
DO $function$
DECLARE d text; anchor text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO d;
  anchor := '  PERFORM public.driver_require_current_documents(v_driver_id);';
  IF position(anchor in d)=0 THEN
    RAISE EXCEPTION 'Expected global taxi acceptance document guard not found';
  END IF;
  d:=replace(d,anchor,
    '  -- Current driver and exact vehicle documents are enforced by ' ||
    'driver_is_authorized_vehicle_operator during vehicle selection.');
  IF position('public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,v_scheduled_at)' in d)=0
     AND position('public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,v_scheduled_at)' in d)=0 THEN
    RAISE EXCEPTION 'Vehicle-scoped operator authorization guard missing from Taxi acceptance';
  END IF;
  EXECUTE d;
END
$function$;

-- v422: Local Taxi dispatch can offer only vehicles with a currently valid
-- Admin-approved replacement authorization. Branch-only; production approval required.
DO $$
DECLARE d text;
BEGIN
  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO d;
  IF position('join public.vehicles v on v.driver_id=dp.user_id' in d)=0 THEN
    RAISE EXCEPTION 'Local dispatch candidate vehicle join anchor missing';
  END IF;
  d:=replace(d,
    'join public.vehicles v on v.driver_id=dp.user_id',
    'join public.vehicles v on (v.driver_id=dp.user_id OR public.driver_is_authorized_vehicle_operator(dp.user_id,v.id,v_booking.scheduled_at))');
  IF position('where v.driver_id=v_driver and v.active=true and v.verification_status=''approved''' in d)=0 THEN
    RAISE EXCEPTION 'Local dispatch vehicle revalidation anchor missing';
  END IF;
  d:=replace(d,
    'where v.driver_id=v_driver and v.active=true and v.verification_status=''approved''',
    'where public.driver_is_authorized_vehicle_operator(v_driver,v.id,v_booking.scheduled_at) and v.active=true and v.verification_status=''approved''');
  EXECUTE d;

  SELECT pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) INTO d;
  IF position('join public.vehicles v on v.driver_id=dp.user_id' in d)=0 THEN
    RAISE EXCEPTION 'Local dispatch trigger candidate vehicle join anchor missing';
  END IF;
  d:=replace(d,
    'join public.vehicles v on v.driver_id=dp.user_id',
    'join public.vehicles v on (v.driver_id=dp.user_id OR public.driver_is_authorized_vehicle_operator(dp.user_id,v.id,new.scheduled_at))');
  EXECUTE d;

  SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO d;
  IF position('and v.driver_id=v_driver_id and v.active=true' in d)=0 THEN
    RAISE EXCEPTION 'Personal booking vehicle authorization anchor missing';
  END IF;
  d:=replace(d,
    'and v.driver_id=v_driver_id and v.active=true',
    'and public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,b.scheduled_at) and v.active=true');

  IF position('where v.driver_id=v_driver_id and v.active=true' in d)=0 THEN
    RAISE EXCEPTION 'Local booking vehicle authorization anchor missing';
  END IF;
  d:=replace(d,
    'where v.driver_id=v_driver_id and v.active=true',
    'where public.driver_is_authorized_vehicle_operator(v_driver_id,v.id,b.scheduled_at) and v.active=true');
  EXECUTE d;
END $$;

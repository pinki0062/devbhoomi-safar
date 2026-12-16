-- v396: Prevent one Driver from declaring overlapping Personal Outstation routes.
-- Use route duration + 60 minute buffer, with a 2-hour minimum safety window.
DO $$
DECLARE v_def text;
DECLARE v_old text := $old$  UPDATE public.driver_personal_outstation_routes SET active=false,updated_at=now()
    WHERE driver_id=v_driver AND vehicle_id=p_vehicle_id AND active=true AND departure_at BETWEEN p_departure_at-interval '90 minutes' AND p_departure_at+interval '90 minutes';$old$;
DECLARE v_new text := $new$  IF EXISTS (
    SELECT 1 FROM public.driver_personal_outstation_routes r
    WHERE r.driver_id=v_driver AND r.active=true
      AND r.departure_at < p_departure_at + make_interval(mins => greatest(120,p_route_duration_minutes+60))
      AND r.departure_at + make_interval(mins => greatest(120,r.route_duration_minutes+60)) > p_departure_at
  ) THEN RAISE EXCEPTION 'आपकी दूसरी Personal Outstation Route का समय इससे टकरा रहा है। पहले पुराना Route बंद करें या अलग समय चुनें।'; END IF;$new$;
BEGIN
 SELECT pg_get_functiondef('public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer)'::regprocedure) INTO v_def;
 IF position('दूसरी Personal Outstation Route' in v_def)=0 THEN
  v_def:=replace(v_def,v_old,v_new);
  IF position('दूसरी Personal Outstation Route' in v_def)=0 THEN RAISE EXCEPTION 'Could not add driver route schedule overlap check'; END IF;
  v_def:=replace(v_def,'AND v.rc_capacity_verified=true AND v.rc_passenger_capacity>=2 AND lower(v.category) NOT IN',
    'AND v.rc_capacity_verified=true AND v.rc_passenger_capacity>=2 AND v.rto_fare_category IS NOT NULL AND lower(v.category) NOT IN');
  EXECUTE v_def;
 END IF;
END $$;

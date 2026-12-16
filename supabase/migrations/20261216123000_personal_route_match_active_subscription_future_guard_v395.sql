-- v395: Do not quote a Personal Outstation route for an expired Driver subscription
-- or a route that is already too close/past to be a practical departure.
DO $$
DECLARE v_def text;
DECLARE v_old text := 'JOIN public.driver_profiles dp ON dp.user_id=r.driver_id';
DECLARE v_new text := 'JOIN public.driver_profiles dp ON dp.user_id=r.driver_id
 JOIN public.driver_subscriptions ds ON ds.driver_id=dp.user_id
  AND (ds.exempt_by_admin=true OR (ds.status=''trialing'' AND ds.trial_ends_at>now()) OR (ds.status=''active'' AND ds.current_period_end>now()))';
BEGIN
 SELECT pg_get_functiondef('public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamptz,text)'::regprocedure) INTO v_def;
 IF position('JOIN public.driver_subscriptions ds' in v_def)=0 THEN
  v_def:=replace(v_def,v_old,v_new);
  IF position('JOIN public.driver_subscriptions ds' in v_def)=0 THEN RAISE EXCEPTION 'Could not add active subscription filter to route matching'; END IF;
  EXECUTE v_def;
 END IF;
END $$;
DO $$
DECLARE v_def text;
BEGIN
 SELECT pg_get_functiondef('public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamptz,text)'::regprocedure) INTO v_def;
 IF position('r.departure_at>=now()+interval ''15 minutes''' in v_def)=0 THEN
  v_def:=replace(v_def,'WHERE r.active=true AND r.departure_at BETWEEN',
    'WHERE r.active=true AND r.departure_at>=now()+interval ''15 minutes'' AND r.departure_at BETWEEN');
  IF position('r.departure_at>=now()+interval ''15 minutes''' in v_def)=0 THEN RAISE EXCEPTION 'Could not add future departure guard'; END IF;
  EXECUTE v_def;
 END IF;
END $$;

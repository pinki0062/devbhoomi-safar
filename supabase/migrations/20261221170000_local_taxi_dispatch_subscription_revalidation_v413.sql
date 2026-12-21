-- v413: Fix missing subscription JOIN in dispatch start and revalidate subscription
-- while rebuilding the candidate queue and before offering the next Driver.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) INTO v_def;
  v_old := 'join public.vehicles v on v.driver_id=dp.user_id' || chr(10) ||
    'where dp.verification_status=''approved'' and dp.online=true';
  v_new := 'join public.vehicles v on v.driver_id=dp.user_id' || chr(10) ||
    'join public.driver_subscriptions s on s.driver_id=dp.user_id' || chr(10) ||
    'where dp.verification_status=''approved'' and dp.online=true';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch start subscription join anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;

  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO v_def;
  v_old := 'join public.vehicles v on v.driver_id=dp.user_id' || chr(10) ||
    'where dp.verification_status=''approved'' and dp.online=true';
  v_new := 'join public.vehicles v on v.driver_id=dp.user_id' || chr(10) ||
    'join public.driver_subscriptions s on s.driver_id=dp.user_id' || chr(10) ||
    'where dp.verification_status=''approved'' and dp.online=true';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch rescan subscription join anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := 'and lower(v.category)=lower(v_booking.vehicle_category)' || chr(10) || 'and not exists (';
  v_new := 'and lower(v.category)=lower(v_booking.vehicle_category)' || chr(10) ||
    'and (s.exempt_by_admin=true or (s.status=''trialing'' and s.trial_ends_at>now()) or (s.status=''active'' and s.current_period_end>now()))' || chr(10) || 'and not exists (';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch rescan subscription status anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := 'select exists (' || chr(10) || 'select 1 from public.vehicles v' || chr(10) ||
    'where v.driver_id=v_driver and v.active=true and v.verification_status=''approved''' || chr(10) ||
    'and (v_booking.vehicle_category is null or lower(v.category)=lower(v_booking.vehicle_category))' || chr(10) || ') into v_subscription_ok;';
  v_new := 'select exists (' || chr(10) || 'select 1 from public.driver_subscriptions s' || chr(10) ||
    'where s.driver_id=v_driver and (s.exempt_by_admin=true' || chr(10) ||
    'or (s.status=''trialing'' and s.trial_ends_at>now())' || chr(10) ||
    'or (s.status=''active'' and s.current_period_end>now()))' || chr(10) || ') into v_subscription_ok;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch candidate subscription revalidation anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;
-- Align legacy Driver subscription and vehicle-fare actions with the current Admin account model.
-- Owner-only: manual subscription payment review.
-- Driver Verification permission: approval-linked one-time trial and vehicle fare classification.
-- Apply to isolated Staging first. Do not apply to Production without separate approval.

CREATE OR REPLACE FUNCTION public.admin_list_driver_subscription_payments()
RETURNS TABLE(
  payment_id uuid,
  driver_id uuid,
  driver_name text,
  driver_phone text,
  plan_id text,
  plan_name text,
  amount_inr numeric,
  payment_status text,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only active Admin Owner can review subscription payments'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT sp.id, sp.driver_id, COALESCE(pr.full_name,''), COALESCE(pr.phone,''),
         sp.plan_id, COALESCE(spl.name,sp.plan_id), sp.amount_inr, sp.status, sp.created_at
  FROM public.subscription_payments sp
  LEFT JOIN public.profiles pr ON pr.id=sp.driver_id
  LEFT JOIN public.subscription_plans spl ON spl.id=sp.plan_id
  WHERE sp.status IN ('pending','under_review','paid','failed')
  ORDER BY sp.created_at DESC
  LIMIT 300;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_review_driver_subscription_payment(
  p_payment_id uuid,
  p_decision text,
  p_admin_note text DEFAULT NULL
)
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE
  v_payment public.subscription_payments%ROWTYPE;
  v_plan public.subscription_plans%ROWTYPE;
  v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only active Admin Owner can review subscription payments'
      USING ERRCODE = '42501';
  END IF;
  IF p_decision NOT IN ('paid','failed') THEN
    RAISE EXCEPTION 'Decision must be paid or failed';
  END IF;

  SELECT * INTO v_payment
  FROM public.subscription_payments
  WHERE id=p_payment_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Payment request not found'; END IF;
  IF v_payment.status NOT IN ('pending','under_review') THEN
    RAISE EXCEPTION 'Payment request has already been reviewed';
  END IF;

  IF p_decision='failed' THEN
    UPDATE public.subscription_payments
    SET status='failed',
        metadata=metadata||jsonb_build_object(
          'admin_note',COALESCE(p_admin_note,''),
          'reviewed_by',auth.uid(),
          'reviewed_at',now()
        )
    WHERE id=p_payment_id;
    INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details)
    VALUES(v_payment.driver_id,v_payment.subscription_id,'payment_rejected',
      jsonb_build_object('payment_id',p_payment_id,'admin_note',COALESCE(p_admin_note,'')));
    RETURN NULL;
  END IF;

  SELECT * INTO v_plan
  FROM public.subscription_plans
  WHERE id=v_payment.plan_id AND active=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'Plan is no longer active'; END IF;

  UPDATE public.driver_subscriptions
  SET plan_id=v_plan.id,
      status='active',
      current_period_start=CASE WHEN current_period_end>now() THEN current_period_start ELSE now() END,
      current_period_end=GREATEST(COALESCE(current_period_end,now()),now())
        +(v_plan.duration_days||' days')::interval,
      updated_at=now()
  WHERE driver_id=v_payment.driver_id
  RETURNING current_period_end INTO v_end;

  UPDATE public.subscription_payments
  SET status='paid',
      paid_at=now(),
      metadata=metadata||jsonb_build_object(
        'admin_note',COALESCE(p_admin_note,''),
        'reviewed_by',auth.uid(),
        'reviewed_at',now()
      )
  WHERE id=p_payment_id;

  INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details)
  VALUES(v_payment.driver_id,v_payment.subscription_id,'subscription_activated',
    jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,'period_end',v_end));

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_subscription_payment_approved','driver',v_payment.driver_id,
    jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,
      'amount_inr',v_payment.amount_inr,'period_end',v_end));
  RETURN v_end;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_start_driver_subscription_trial(p_driver_id uuid)
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE
  v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles
    WHERE user_id=p_driver_id AND verification_status='approved'
  ) THEN
    RAISE EXCEPTION 'Driver must be Admin-approved before trial activation';
  END IF;

  INSERT INTO public.driver_subscriptions(
    driver_id,trial_started_at,trial_ends_at,trial_used,status
  )
  VALUES(p_driver_id,now(),now()+interval '30 days',true,'trialing')
  ON CONFLICT (driver_id) DO NOTHING;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This driver already has a subscription record; the one-time trial cannot be restarted';
  END IF;

  v_end := now()+interval '30 days';
  INSERT INTO public.subscription_events(driver_id,event_type,details)
  VALUES(p_driver_id,'trial_started',
    jsonb_build_object('duration_days',30,'starts_after_admin_approval',true));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_subscription_trial_started','driver',p_driver_id,
    jsonb_build_object('trial_days',30,'trial_ends_at',v_end));
  RETURN v_end;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_vehicle_fare_class(
  p_vehicle_id uuid,
  p_fare_category text,
  p_ac_type text
)
RETURNS public.vehicles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $function$
DECLARE
  v public.vehicles%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_fare_category NOT IN ('sadharan','deluxe','luxury','super_luxury') THEN
    RAISE EXCEPTION 'Invalid RTO fare category';
  END IF;
  IF p_ac_type NOT IN ('ac','non_ac','not_applicable') THEN
    RAISE EXCEPTION 'Invalid AC type';
  END IF;
  IF p_fare_category IN ('luxury','super_luxury') AND p_ac_type <> 'not_applicable' THEN
    RAISE EXCEPTION 'AC/Non-AC is not applicable for this RTO fare category';
  END IF;

  UPDATE public.vehicles
  SET rto_fare_category=p_fare_category, ac_type=p_ac_type
  WHERE id=p_vehicle_id
  RETURNING * INTO v;
  IF NOT FOUND THEN RAISE EXCEPTION 'Vehicle not found'; END IF;
  RETURN v;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_list_driver_subscription_payments() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_driver_subscription_payments() TO authenticated;
REVOKE ALL ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_start_driver_subscription_trial(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_start_driver_subscription_trial(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) TO authenticated;

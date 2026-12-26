-- Add fail-closed global OFF guard to legacy drivers' subscription RPCs.
-- Identical previous Staging signatures and behavior when explicitly enabled; rejection remains possible.
CREATE OR REPLACE FUNCTION public.driver_request_subscription(p_plan_id text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE v_user uuid:=auth.uid(); v_plan public.subscription_plans%ROWTYPE; v_subscription uuid; v_payment uuid;
BEGIN
IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
IF NOT EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) THEN RAISE EXCEPTION 'Partner subscription system is disabled' USING ERRCODE='42501'; END IF;
IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user AND verification_status='approved') THEN RAISE EXCEPTION 'Subscription केवल Admin-approved Driver खरीद सकता है।'; END IF;
SELECT * INTO v_plan FROM public.subscription_plans WHERE id=p_plan_id AND active=true;
IF NOT FOUND THEN RAISE EXCEPTION 'Subscription plan उपलब्ध नहीं है।'; END IF;
INSERT INTO public.driver_subscriptions(driver_id,status) VALUES(v_user,'inactive') ON CONFLICT(driver_id) DO UPDATE SET updated_at=now() RETURNING id INTO v_subscription;
IF EXISTS(SELECT 1 FROM public.subscription_payments WHERE driver_id=v_user AND status IN('pending','under_review')) THEN RAISE EXCEPTION 'आपकी एक Subscription Payment Request पहले से Pending है। Admin approval का इंतज़ार करें।'; END IF;
INSERT INTO public.subscription_payments(driver_id,subscription_id,plan_id,amount_inr,provider,status,metadata) VALUES(v_user,v_subscription,p_plan_id,v_plan.price_inr,'manual','pending',jsonb_build_object('source','driver_app','verification_required',true)) RETURNING id INTO v_payment;
INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details) VALUES(v_user,v_subscription,'payment_requested',jsonb_build_object('payment_id',v_payment,'plan_id',p_plan_id,'amount_inr',v_plan.price_inr));
RETURN v_payment;
END; $function$;

CREATE OR REPLACE FUNCTION public.admin_start_driver_subscription_trial(p_driver_id uuid)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) THEN RAISE EXCEPTION 'Partner subscription system is disabled' USING ERRCODE='42501'; END IF;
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

CREATE OR REPLACE FUNCTION public.admin_review_driver_subscription_payment(p_payment_id uuid, p_decision text, p_admin_note text DEFAULT NULL::text)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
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
  IF p_decision IS NULL OR p_decision NOT IN ('paid','failed') THEN
    RAISE EXCEPTION 'Decision must be paid or failed';
  END IF;
  IF p_decision='paid' AND NOT EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) THEN RAISE EXCEPTION 'Partner subscription system is disabled' USING ERRCODE='42501'; END IF;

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

    INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
    VALUES(auth.uid(),'driver_subscription_payment_rejected','driver',v_payment.driver_id,
      jsonb_build_object(
        'payment_id',p_payment_id,
        'amount_inr',v_payment.amount_inr,
        'decision','failed',
        'admin_note',COALESCE(p_admin_note,'')
      ));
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



-- Admin Audit/Security hardening: close two write paths that were not audited.
-- Source-only migration for the isolated Admin feature branch.
-- Do not apply to any Supabase environment without separate approval.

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
  IF p_decision IS NULL OR p_decision NOT IN ('paid','failed') THEN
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
  v_before public.vehicles%ROWTYPE;
  v_after public.vehicles%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN
    RAISE EXCEPTION 'Driver verification permission required' USING ERRCODE = '42501';
  END IF;
  IF p_fare_category IS NULL OR p_fare_category NOT IN ('sadharan','deluxe','luxury','super_luxury') THEN
    RAISE EXCEPTION 'Invalid RTO fare category';
  END IF;
  IF p_ac_type IS NULL OR p_ac_type NOT IN ('ac','non_ac','not_applicable') THEN
    RAISE EXCEPTION 'Invalid AC type';
  END IF;
  IF p_fare_category IN ('luxury','super_luxury') AND p_ac_type <> 'not_applicable' THEN
    RAISE EXCEPTION 'AC/Non-AC is not applicable for this RTO fare category';
  END IF;

  SELECT * INTO v_before
  FROM public.vehicles
  WHERE id=p_vehicle_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Vehicle not found'; END IF;

  UPDATE public.vehicles
  SET rto_fare_category=p_fare_category, ac_type=p_ac_type
  WHERE id=p_vehicle_id
  RETURNING * INTO v_after;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'vehicle_fare_class_updated','vehicle',v_after.id,
    jsonb_build_object(
      'old',jsonb_build_object(
        'rto_fare_category',v_before.rto_fare_category,
        'ac_type',v_before.ac_type
      ),
      'new',jsonb_build_object(
        'rto_fare_category',v_after.rto_fare_category,
        'ac_type',v_after.ac_type
      )
    ));
  RETURN v_after;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_vehicle_fare_class(uuid,text,text) TO authenticated;

-- Audit history is append-only for application/API roles. The Owner reads it
-- through the guarded SECURITY DEFINER RPC above; audit writers insert as their
-- trusted function owner. Do not leave service_role with TRUNCATE capability.
REVOKE ALL PRIVILEGES ON TABLE public.audit_logs FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON TABLE public.audit_logs TO authenticated;


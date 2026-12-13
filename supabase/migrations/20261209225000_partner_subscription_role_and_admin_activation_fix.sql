-- v298: align subscription partner types with the application's persisted role names.
-- The Hotel panel persists as role='hotel'; the subscription domain uses 'hotel_owner'.
CREATE OR REPLACE FUNCTION public.admin_start_partner_subscription_trial(
  p_partner_user_id uuid, p_partner_type text
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE
  v_days integer := 30;
  v_end timestamptz;
  v_id uuid;
  v_required_role text;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id=auth.uid() AND role IN ('owner','admin')
  ) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;

  v_required_role := CASE p_partner_type
    WHEN 'driver' THEN 'driver'
    WHEN 'hotel_owner' THEN 'hotel'
    WHEN 'vehicle_owner' THEN 'vehicle_owner'
    ELSE NULL
  END;
  IF v_required_role IS NULL THEN RAISE EXCEPTION 'Invalid partner type'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=p_partner_user_id AND role=v_required_role) THEN
    RAISE EXCEPTION 'Partner account role not found';
  END IF;

  SELECT COALESCE(MAX(trial_days),30) INTO v_days
  FROM public.partner_subscription_plans
  WHERE partner_type=p_partner_type AND active=true;

  INSERT INTO public.partner_subscriptions(
    partner_user_id,partner_type,status,trial_started_at,trial_ends_at,trial_used
  ) VALUES (
    p_partner_user_id,p_partner_type,'trialing',now(),now()+(v_days||' days')::interval,true
  ) ON CONFLICT(partner_user_id,partner_type) DO NOTHING
  RETURNING id,trial_ends_at INTO v_id,v_end;

  IF v_id IS NULL THEN RAISE EXCEPTION 'Partner subscription already exists; trial cannot be restarted'; END IF;
  INSERT INTO public.partner_subscription_events(subscription_id,actor_id,event_type,details)
  VALUES(v_id,auth.uid(),'trial_started',jsonb_build_object('partner_type',p_partner_type,'trial_days',v_days,'trial_ends_at',v_end));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_trial_started',p_partner_type,p_partner_user_id,
    jsonb_build_object('trial_days',v_days,'trial_ends_at',v_end));
  RETURN v_end;
END; $$;
REVOKE ALL ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) TO authenticated;

-- Admin-only manual activation/renewal RPC. Payment verification remains a human action;
-- this function records the decision and never claims to collect money itself.
CREATE OR REPLACE FUNCTION public.admin_activate_partner_subscription(
  p_partner_user_id uuid,
  p_partner_type text,
  p_plan_id text,
  p_admin_note text DEFAULT NULL
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE
  v_plan public.partner_subscription_plans%ROWTYPE;
  v_sub_id uuid;
  v_end timestamptz;
  v_required_role text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN ('owner','admin')) THEN
    RAISE EXCEPTION 'Owner/Admin permission required';
  END IF;
  v_required_role := CASE p_partner_type
    WHEN 'driver' THEN 'driver'
    WHEN 'hotel_owner' THEN 'hotel'
    WHEN 'vehicle_owner' THEN 'vehicle_owner'
    ELSE NULL
  END;
  IF v_required_role IS NULL THEN RAISE EXCEPTION 'Invalid partner type'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=p_partner_user_id AND role=v_required_role) THEN
    RAISE EXCEPTION 'Partner account role not found';
  END IF;
  SELECT * INTO v_plan FROM public.partner_subscription_plans
  WHERE id=p_plan_id AND partner_type=p_partner_type AND active=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active plan for this partner type not found'; END IF;

  INSERT INTO public.partner_subscriptions(partner_user_id,partner_type,status)
  VALUES(p_partner_user_id,p_partner_type,'inactive')
  ON CONFLICT(partner_user_id,partner_type) DO NOTHING;
  SELECT id INTO v_sub_id FROM public.partner_subscriptions
  WHERE partner_user_id=p_partner_user_id AND partner_type=p_partner_type FOR UPDATE;

  UPDATE public.partner_subscriptions SET
    plan_id=v_plan.id,
    status='active',
    current_period_start=CASE WHEN current_period_end>now() THEN current_period_start ELSE now() END,
    current_period_end=GREATEST(COALESCE(current_period_end,now()),now())+(v_plan.duration_days||' days')::interval,
    updated_at=now()
  WHERE id=v_sub_id RETURNING current_period_end INTO v_end;

  INSERT INTO public.partner_subscription_events(subscription_id,actor_id,event_type,details)
  VALUES(v_sub_id,auth.uid(),'admin_activated_or_renewed',jsonb_build_object(
    'partner_type',p_partner_type,'plan_id',v_plan.id,'price_inr',v_plan.price_inr,
    'duration_days',v_plan.duration_days,'admin_note',COALESCE(p_admin_note,''),'period_end',v_end
  ));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_admin_activated',p_partner_type,p_partner_user_id,
    jsonb_build_object('plan_id',v_plan.id,'price_inr',v_plan.price_inr,'period_end',v_end,'admin_note',COALESCE(p_admin_note,'')));
  RETURN v_end;
END; $$;
REVOKE ALL ON FUNCTION public.admin_activate_partner_subscription(uuid,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_activate_partner_subscription(uuid,text,text,text) TO authenticated;

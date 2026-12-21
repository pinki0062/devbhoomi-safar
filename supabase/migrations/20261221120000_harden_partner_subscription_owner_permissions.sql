-- 2026-12-21: harden partner subscription authorization against the
-- application's canonical admin_accounts model. Owner-only until a dedicated
-- subscription_management permission is explicitly introduced and reviewed.
-- This migration is source-only until separately approved and applied.

CREATE OR REPLACE FUNCTION public.admin_upsert_partner_subscription_plan(
  p_id text, p_partner_type text, p_name text, p_duration_days integer,
  p_price_inr numeric, p_trial_days integer DEFAULT 30,
  p_active boolean DEFAULT false, p_metadata jsonb DEFAULT '{}'::jsonb
) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can manage subscription plans';
  END IF;
  IF p_id IS NULL OR btrim(p_id) = '' OR p_name IS NULL OR btrim(p_name) = ''
     OR p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner')
     OR p_duration_days IS NULL OR p_duration_days <= 0
     OR p_price_inr IS NULL OR p_price_inr < 0
     OR p_trial_days IS NULL OR p_trial_days NOT BETWEEN 0 AND 365
     OR p_metadata IS NULL OR jsonb_typeof(p_metadata) <> 'object' THEN
    RAISE EXCEPTION 'Invalid partner plan values';
  END IF;

  INSERT INTO public.partner_subscription_plans
    (id,partner_type,name,duration_days,price_inr,trial_days,active,metadata,updated_at)
  VALUES
    (btrim(p_id),p_partner_type,btrim(p_name),p_duration_days,p_price_inr,
     p_trial_days,COALESCE(p_active,false),p_metadata,now())
  ON CONFLICT(id) DO UPDATE SET
    partner_type=excluded.partner_type,name=excluded.name,
    duration_days=excluded.duration_days,price_inr=excluded.price_inr,
    trial_days=excluded.trial_days,active=excluded.active,
    metadata=excluded.metadata,updated_at=now();

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_plan_upserted','subscription_plan',NULL,
    jsonb_build_object('plan_id',btrim(p_id),'partner_type',p_partner_type,
      'duration_days',p_duration_days,'price_inr',p_price_inr,
      'trial_days',p_trial_days,'active',COALESCE(p_active,false)));
  RETURN btrim(p_id);
END; $$;

CREATE OR REPLACE FUNCTION public.admin_start_partner_subscription_trial(
  p_partner_user_id uuid,p_partner_type text
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_days integer:=30; v_end timestamptz; v_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can start partner trials';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.partner_subscription_settings
    WHERE id=true AND enabled=true
  ) THEN
    RAISE EXCEPTION 'Partner subscription system is disabled; enable it before starting trials';
  END IF;
  IF p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') OR p_partner_user_id IS NULL THEN
    RAISE EXCEPTION 'Invalid partner identity';
  END IF;
  IF (p_partner_type='driver' AND NOT EXISTS (
        SELECT 1 FROM public.driver_profiles WHERE user_id=p_partner_user_id
      )) OR (p_partner_type='hotel_owner' AND NOT EXISTS (
        SELECT 1 FROM public.hotels WHERE owner_id=p_partner_user_id
      )) OR (p_partner_type='vehicle_owner' AND NOT EXISTS (
        SELECT 1 FROM public.vehicles WHERE owner_id=p_partner_user_id
      )) THEN
    RAISE EXCEPTION 'Partner account not found for selected partner type';
  END IF;
  SELECT COALESCE(MAX(trial_days),30) INTO v_days
  FROM public.partner_subscription_plans
  WHERE partner_type=p_partner_type AND active=true;

  INSERT INTO public.partner_subscriptions
    (partner_user_id,partner_type,status,trial_started_at,trial_ends_at,trial_used)
  VALUES (p_partner_user_id,p_partner_type,'trialing',now(),
    now()+(v_days||' days')::interval,true)
  ON CONFLICT(partner_user_id,partner_type) DO NOTHING
  RETURNING id,trial_ends_at INTO v_id,v_end;
  IF v_id IS NULL THEN
    RAISE EXCEPTION 'Partner subscription already exists; trial cannot be restarted';
  END IF;
  INSERT INTO public.partner_subscription_events(subscription_id,actor_id,event_type,details)
  VALUES(v_id,auth.uid(),'trial_started',
    jsonb_build_object('partner_type',p_partner_type,'trial_days',v_days,'trial_ends_at',v_end));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_trial_started',p_partner_type,p_partner_user_id,
    jsonb_build_object('trial_days',v_days,'trial_ends_at',v_end));
  RETURN v_end;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_activate_partner_subscription(
  p_partner_user_id uuid,p_partner_type text,p_plan_id text,p_admin_note text DEFAULT NULL
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_plan public.partner_subscription_plans%ROWTYPE;
  v_sub_id uuid; v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can activate partner subscriptions';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.partner_subscription_settings
    WHERE id=true AND enabled=true
  ) THEN
    RAISE EXCEPTION 'Partner subscription system is disabled; enable it before activation';
  END IF;
  IF p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') OR p_partner_user_id IS NULL THEN
    RAISE EXCEPTION 'Invalid partner identity';
  END IF;
  IF (p_partner_type='driver' AND NOT EXISTS (
        SELECT 1 FROM public.driver_profiles WHERE user_id=p_partner_user_id
      )) OR (p_partner_type='hotel_owner' AND NOT EXISTS (
        SELECT 1 FROM public.hotels WHERE owner_id=p_partner_user_id
      )) OR (p_partner_type='vehicle_owner' AND NOT EXISTS (
        SELECT 1 FROM public.vehicles WHERE owner_id=p_partner_user_id
      )) THEN
    RAISE EXCEPTION 'Partner account not found for selected partner type';
  END IF;
  SELECT * INTO v_plan FROM public.partner_subscription_plans
  WHERE id=p_plan_id AND partner_type=p_partner_type AND active=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active plan for this partner type not found'; END IF;

  INSERT INTO public.partner_subscriptions(partner_user_id,partner_type,status)
  VALUES(p_partner_user_id,p_partner_type,'inactive')
  ON CONFLICT(partner_user_id,partner_type) DO NOTHING;
  SELECT id INTO v_sub_id FROM public.partner_subscriptions
  WHERE partner_user_id=p_partner_user_id AND partner_type=p_partner_type FOR UPDATE;

  UPDATE public.partner_subscriptions SET plan_id=v_plan.id,status='active',
    current_period_start=CASE WHEN current_period_end>now()
      THEN current_period_start ELSE now() END,
    current_period_end=GREATEST(COALESCE(current_period_end,now()),now())
      +(v_plan.duration_days||' days')::interval,
    updated_at=now()
  WHERE id=v_sub_id RETURNING current_period_end INTO v_end;

  INSERT INTO public.partner_subscription_events(subscription_id,actor_id,event_type,details)
  VALUES(v_sub_id,auth.uid(),'admin_activated_or_renewed',
    jsonb_build_object('partner_type',p_partner_type,'plan_id',v_plan.id,
      'price_inr',v_plan.price_inr,'duration_days',v_plan.duration_days,
      'admin_note',COALESCE(p_admin_note,''),'period_end',v_end,
      'payment_verified',false));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_admin_activated',p_partner_type,p_partner_user_id,
    jsonb_build_object('plan_id',v_plan.id,'price_inr',v_plan.price_inr,
      'period_end',v_end,'admin_note',COALESCE(p_admin_note,''),'payment_verified',false));
  RETURN v_end;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_list_partner_subscriptions()
RETURNS TABLE (
  partner_user_id uuid, partner_type text, partner_name text, phone text,
  status text, plan_id text, trial_ends_at timestamptz,
  current_period_end timestamptz, exempt_by_admin boolean
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='public','pg_temp' AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can view the partner subscription registry';
  END IF;
  RETURN QUERY
  SELECT ps.partner_user_id,ps.partner_type,
    COALESCE(NULLIF(p.full_name,''),NULLIF(u.raw_user_meta_data->>'full_name',''),'Partner'),
    u.phone,
    CASE WHEN ps.exempt_by_admin THEN 'exempt'
      WHEN ps.status='trialing' AND ps.trial_ends_at<=now() THEN 'expired'
      WHEN ps.status='active' AND ps.current_period_end<=now() THEN 'expired'
      ELSE ps.status END,
    ps.plan_id,ps.trial_ends_at,ps.current_period_end,ps.exempt_by_admin
  FROM public.partner_subscriptions ps
  LEFT JOIN public.profiles p ON p.id=ps.partner_user_id
  LEFT JOIN auth.users u ON u.id=ps.partner_user_id
  ORDER BY ps.updated_at DESC;
END; $$;

-- Partners may check only their own subscription. Admin-side operations above
-- use the Owner-gated RPCs, not this partner-facing helper.
CREATE OR REPLACE FUNCTION public.partner_subscription_is_valid(
  p_partner_user_id uuid,p_partner_type text
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='public','pg_temp' AS $$
  SELECT auth.uid() IS NOT NULL AND auth.uid()=p_partner_user_id
    AND p_partner_type IN ('driver','hotel_owner','vehicle_owner')
    AND EXISTS (
      SELECT 1 FROM public.partner_subscription_settings cfg
      WHERE cfg.id=true AND cfg.enabled=true
    )
    AND EXISTS (
      SELECT 1 FROM public.partner_subscriptions ps
      WHERE ps.partner_user_id=auth.uid() AND ps.partner_type=p_partner_type
        AND (ps.exempt_by_admin
          OR (ps.status='trialing' AND ps.trial_ends_at>now())
          OR (ps.status='active' AND ps.current_period_end>now()))
    )
$$;

-- Align table reads with the same Owner boundary. Partner self-read remains.
DROP POLICY IF EXISTS partner_subscription_plans_read_active ON public.partner_subscription_plans;
CREATE POLICY partner_subscription_plans_read_active
ON public.partner_subscription_plans FOR SELECT TO authenticated
USING (active OR public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscriptions_read_self_admin ON public.partner_subscriptions;
CREATE POLICY partner_subscriptions_read_self_admin
ON public.partner_subscriptions FOR SELECT TO authenticated
USING (partner_user_id=auth.uid() OR public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscription_events_read_self_admin ON public.partner_subscription_events;
CREATE POLICY partner_subscription_events_read_self_admin
ON public.partner_subscription_events FOR SELECT TO authenticated
USING (
  EXISTS (SELECT 1 FROM public.partner_subscriptions ps
    WHERE ps.id=subscription_id AND ps.partner_user_id=auth.uid())
  OR public.is_devboomi_owner()
);

REVOKE ALL ON FUNCTION public.admin_upsert_partner_subscription_plan(text,text,text,integer,numeric,integer,boolean,jsonb) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_activate_partner_subscription(uuid,text,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_list_partner_subscriptions() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.partner_subscription_is_valid(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_partner_subscription_plan(text,text,text,integer,numeric,integer,boolean,jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_activate_partner_subscription(uuid,text,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_partner_subscriptions() TO authenticated;
GRANT EXECUTE ON FUNCTION public.partner_subscription_is_valid(uuid,text) TO authenticated;


-- Owner-only master switch. OFF is the launch default and must not block
-- registration or ordinary partner app use. This setting controls only the
-- future partner-subscription feature; no payment/deposit/receipt is created.
CREATE OR REPLACE FUNCTION public.admin_get_partner_subscription_settings()
RETURNS TABLE(enabled boolean, updated_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path='public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can view subscription settings'
      USING ERRCODE='42501';
  END IF;
  RETURN QUERY
    SELECT s.enabled,s.updated_at
    FROM public.partner_subscription_settings s
    WHERE s.id=true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_partner_subscription_enabled(
  p_enabled boolean
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path='public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only the active Owner can change subscription settings'
      USING ERRCODE='42501';
  END IF;
  IF p_enabled IS NULL THEN
    RAISE EXCEPTION 'Subscription setting must be explicitly ON or OFF';
  END IF;

  INSERT INTO public.partner_subscription_settings(id,enabled,updated_by,updated_at)
  VALUES(true,p_enabled,auth.uid(),now())
  ON CONFLICT(id) DO UPDATE
    SET enabled=EXCLUDED.enabled,updated_by=EXCLUDED.updated_by,updated_at=now();

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'partner_subscription_master_switch_updated',
    'partner_subscription_settings',NULL,
    jsonb_build_object('enabled',p_enabled,
      'note','Master switch only; no payment, deposit or receipt was created'));

  RETURN p_enabled;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_get_partner_subscription_settings() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_set_partner_subscription_enabled(boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_get_partner_subscription_settings() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_partner_subscription_enabled(boolean) TO authenticated;

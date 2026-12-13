-- Partner-wide subscription foundation (Driver, Hotel Owner, Vehicle Owner).
-- Keeps the legacy driver subscription tables intact for backward compatibility.
CREATE TABLE IF NOT EXISTS public.partner_subscription_plans (
  id text PRIMARY KEY,
  partner_type text NOT NULL CHECK (partner_type IN ('driver','hotel_owner','vehicle_owner')),
  name text NOT NULL,
  duration_days integer NOT NULL CHECK (duration_days > 0),
  price_inr numeric(10,2) NOT NULL CHECK (price_inr >= 0),
  trial_days integer NOT NULL DEFAULT 30 CHECK (trial_days BETWEEN 0 AND 365),
  active boolean NOT NULL DEFAULT true,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS public.partner_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  partner_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  partner_type text NOT NULL CHECK (partner_type IN ('driver','hotel_owner','vehicle_owner')),
  plan_id text REFERENCES public.partner_subscription_plans(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'inactive' CHECK (status IN ('inactive','trialing','active','expired','suspended')),
  trial_started_at timestamptz,
  trial_ends_at timestamptz,
  trial_used boolean NOT NULL DEFAULT false,
  current_period_start timestamptz,
  current_period_end timestamptz,
  exempt_by_admin boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(partner_user_id, partner_type),
  CHECK ((trial_started_at IS NULL AND trial_ends_at IS NULL) OR (trial_started_at IS NOT NULL AND trial_ends_at > trial_started_at))
);
CREATE TABLE IF NOT EXISTS public.partner_subscription_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subscription_id uuid NOT NULL REFERENCES public.partner_subscriptions(id) ON DELETE RESTRICT,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS partner_subscriptions_status_expiry_idx ON public.partner_subscriptions(partner_type,status,current_period_end);
CREATE INDEX IF NOT EXISTS partner_subscription_events_sub_created_idx ON public.partner_subscription_events(subscription_id,created_at DESC);
ALTER TABLE public.partner_subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partner_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partner_subscription_events ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.partner_subscription_plans, public.partner_subscriptions, public.partner_subscription_events TO authenticated;
DROP POLICY IF EXISTS partner_subscription_plans_read_active ON public.partner_subscription_plans;
CREATE POLICY partner_subscription_plans_read_active ON public.partner_subscription_plans FOR SELECT TO authenticated USING (active);
DROP POLICY IF EXISTS partner_subscriptions_read_self_admin ON public.partner_subscriptions;
CREATE POLICY partner_subscriptions_read_self_admin ON public.partner_subscriptions FOR SELECT TO authenticated USING (partner_user_id=auth.uid() OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN ('owner','admin','operator')));
DROP POLICY IF EXISTS partner_subscription_events_read_self_admin ON public.partner_subscription_events;
CREATE POLICY partner_subscription_events_read_self_admin ON public.partner_subscription_events FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.partner_subscriptions ps WHERE ps.id=subscription_id AND (ps.partner_user_id=auth.uid() OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN ('owner','admin','operator')))));

CREATE OR REPLACE FUNCTION public.admin_upsert_partner_subscription_plan(
  p_id text, p_partner_type text, p_name text, p_duration_days integer,
  p_price_inr numeric, p_trial_days integer DEFAULT 30, p_active boolean DEFAULT true,
  p_metadata jsonb DEFAULT '{}'::jsonb
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN ('owner','admin')) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;
  IF p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') OR p_duration_days<=0 OR p_price_inr<0 OR p_trial_days NOT BETWEEN 0 AND 365 THEN RAISE EXCEPTION 'Invalid partner plan values'; END IF;
  INSERT INTO public.partner_subscription_plans(id,partner_type,name,duration_days,price_inr,trial_days,active,metadata,updated_at)
  VALUES (p_id,p_partner_type,p_name,p_duration_days,p_price_inr,p_trial_days,p_active,COALESCE(p_metadata,'{}'::jsonb),now())
  ON CONFLICT(id) DO UPDATE SET partner_type=excluded.partner_type,name=excluded.name,duration_days=excluded.duration_days,price_inr=excluded.price_inr,trial_days=excluded.trial_days,active=excluded.active,metadata=excluded.metadata,updated_at=now();
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'partner_subscription_plan_upserted','subscription_plan',p_id,jsonb_build_object('partner_type',p_partner_type,'duration_days',p_duration_days,'price_inr',p_price_inr,'trial_days',p_trial_days,'active',p_active));
  RETURN p_id;
END; $$;
REVOKE ALL ON FUNCTION public.admin_upsert_partner_subscription_plan(text,text,text,integer,numeric,integer,boolean,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_upsert_partner_subscription_plan(text,text,text,integer,numeric,integer,boolean,jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_start_partner_subscription_trial(p_partner_user_id uuid,p_partner_type text)
RETURNS timestamptz LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_days integer:=30; v_end timestamptz; v_id uuid;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN ('owner','admin')) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;
  IF p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') THEN RAISE EXCEPTION 'Invalid partner type'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id=p_partner_user_id AND role=p_partner_type) THEN RAISE EXCEPTION 'Partner account role not found'; END IF;
  SELECT COALESCE(max(trial_days),30) INTO v_days FROM public.partner_subscription_plans WHERE partner_type=p_partner_type AND active=true;
  INSERT INTO public.partner_subscriptions(partner_user_id,partner_type,status,trial_started_at,trial_ends_at,trial_used)
  VALUES(p_partner_user_id,p_partner_type,'trialing',now(),now()+(v_days||' days')::interval,true)
  ON CONFLICT(partner_user_id,partner_type) DO NOTHING RETURNING id,trial_ends_at INTO v_id,v_end;
  IF v_id IS NULL THEN RAISE EXCEPTION 'Partner subscription already exists; trial cannot be restarted'; END IF;
  INSERT INTO public.partner_subscription_events(subscription_id,actor_id,event_type,details) VALUES(v_id,auth.uid(),'trial_started',jsonb_build_object('partner_type',p_partner_type,'trial_days',v_days,'trial_ends_at',v_end));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'partner_subscription_trial_started',p_partner_type,p_partner_user_id,jsonb_build_object('trial_days',v_days,'trial_ends_at',v_end));
  RETURN v_end;
END; $$;
REVOKE ALL ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_start_partner_subscription_trial(uuid,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.partner_subscription_is_valid(p_partner_user_id uuid,p_partner_type text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='public','pg_temp' AS $$
  SELECT EXISTS (SELECT 1 FROM public.partner_subscriptions ps WHERE ps.partner_user_id=p_partner_user_id AND ps.partner_type=p_partner_type AND (ps.exempt_by_admin OR (ps.status='trialing' AND ps.trial_ends_at>now()) OR (ps.status='active' AND ps.current_period_end>now())))
$$;
REVOKE ALL ON FUNCTION public.partner_subscription_is_valid(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.partner_subscription_is_valid(uuid,text) TO authenticated;

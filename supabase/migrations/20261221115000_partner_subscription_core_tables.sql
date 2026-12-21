-- Partner subscription core schema.
-- Source-only migration: do not apply to live Supabase without separate approval.
-- Subscription enforcement and all plans are OFF by default. No payment gateway,
-- payment verification, security deposit, or receipt is created by this schema.

CREATE TABLE IF NOT EXISTS public.partner_subscription_settings (
  id boolean PRIMARY KEY DEFAULT true CHECK (id = true),
  enabled boolean NOT NULL DEFAULT false,
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.partner_subscription_settings (id, enabled)
VALUES (true, false)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.partner_subscription_plans (
  id text PRIMARY KEY CHECK (length(btrim(id)) BETWEEN 1 AND 100),
  partner_type text NOT NULL CHECK (partner_type IN ('driver','hotel_owner','vehicle_owner')),
  name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 160),
  duration_days integer NOT NULL CHECK (duration_days BETWEEN 1 AND 3650),
  price_inr numeric(12,2) NOT NULL DEFAULT 0 CHECK (price_inr >= 0),
  trial_days integer NOT NULL DEFAULT 0 CHECK (trial_days BETWEEN 0 AND 365),
  active boolean NOT NULL DEFAULT false,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(metadata) = 'object'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- This table may already exist from the earlier partner subscription foundation.
-- CREATE TABLE IF NOT EXISTS does not update its old active=true default.
ALTER TABLE public.partner_subscription_plans
  ALTER COLUMN active SET DEFAULT false;

CREATE TABLE IF NOT EXISTS public.partner_subscriptions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  partner_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  partner_type text NOT NULL CHECK (partner_type IN ('driver','hotel_owner','vehicle_owner')),
  status text NOT NULL DEFAULT 'inactive'
    CHECK (status IN ('inactive','trialing','active','expired','cancelled')),
  plan_id text REFERENCES public.partner_subscription_plans(id) ON DELETE SET NULL,
  trial_started_at timestamptz,
  trial_ends_at timestamptz,
  trial_used boolean NOT NULL DEFAULT false,
  current_period_start timestamptz,
  current_period_end timestamptz,
  exempt_by_admin boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (partner_user_id, partner_type),
  CHECK (trial_ends_at IS NULL OR trial_started_at IS NULL OR trial_ends_at > trial_started_at),
  CHECK (current_period_end IS NULL OR current_period_start IS NULL OR current_period_end > current_period_start)
);

CREATE TABLE IF NOT EXISTS public.partner_subscription_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subscription_id uuid NOT NULL REFERENCES public.partner_subscriptions(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (length(btrim(event_type)) BETWEEN 1 AND 100),
  details jsonb NOT NULL DEFAULT '{}'::jsonb CHECK (jsonb_typeof(details) = 'object'),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS partner_subscriptions_partner_idx
  ON public.partner_subscriptions (partner_user_id, partner_type);
CREATE INDEX IF NOT EXISTS partner_subscriptions_status_idx
  ON public.partner_subscriptions (status, updated_at DESC);
CREATE INDEX IF NOT EXISTS partner_subscription_events_subscription_idx
  ON public.partner_subscription_events (subscription_id, created_at DESC);
CREATE INDEX IF NOT EXISTS partner_subscription_plans_type_active_idx
  ON public.partner_subscription_plans (partner_type, active, duration_days);

ALTER TABLE public.partner_subscription_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partner_subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partner_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partner_subscription_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS partner_subscription_settings_owner_read ON public.partner_subscription_settings;
CREATE POLICY partner_subscription_settings_owner_read
  ON public.partner_subscription_settings FOR SELECT TO authenticated
  USING (public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscription_plans_read_active ON public.partner_subscription_plans;
CREATE POLICY partner_subscription_plans_read_active
  ON public.partner_subscription_plans FOR SELECT TO authenticated
  USING (active OR public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscriptions_read_self_admin ON public.partner_subscriptions;
CREATE POLICY partner_subscriptions_read_self_admin
  ON public.partner_subscriptions FOR SELECT TO authenticated
  USING (partner_user_id = auth.uid() OR public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscription_events_read_self_admin ON public.partner_subscription_events;
CREATE POLICY partner_subscription_events_read_self_admin
  ON public.partner_subscription_events FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.partner_subscriptions ps
      WHERE ps.id = subscription_id AND ps.partner_user_id = auth.uid()
    ) OR public.is_devboomi_owner()
  );

REVOKE ALL ON public.partner_subscription_settings FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.partner_subscription_plans FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.partner_subscriptions FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.partner_subscription_events FROM PUBLIC, anon, authenticated;

GRANT SELECT ON public.partner_subscription_settings TO authenticated;
GRANT SELECT ON public.partner_subscription_plans TO authenticated;
GRANT SELECT ON public.partner_subscriptions TO authenticated;
GRANT SELECT ON public.partner_subscription_events TO authenticated;

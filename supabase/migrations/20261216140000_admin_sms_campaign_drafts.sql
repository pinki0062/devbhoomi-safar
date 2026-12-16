-- Permission-based SMS campaign drafts. No provider delivery is enabled by this migration.
CREATE TABLE IF NOT EXISTS public.sms_marketing_consents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  phone_e164 text NOT NULL,
  audience text NOT NULL CHECK (audience IN ('customer','driver','hotel')),
  consented boolean NOT NULL DEFAULT false,
  consent_source text NOT NULL,
  consented_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id, audience)
);
CREATE INDEX IF NOT EXISTS sms_marketing_consents_active_idx
  ON public.sms_marketing_consents(audience, consented) WHERE consented = true AND revoked_at IS NULL;

CREATE TABLE IF NOT EXISTS public.sms_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL CHECK (length(btrim(title)) BETWEEN 1 AND 120),
  message text NOT NULL CHECK (length(btrim(message)) BETWEEN 1 AND 1000),
  audience text NOT NULL CHECK (audience IN ('customer','driver','hotel')),
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','pending_review','approved','cancelled')),
  eligible_recipient_count integer NOT NULL DEFAULT 0 CHECK (eligible_recipient_count >= 0),
  estimated_cost_paise bigint,
  provider text,
  dlt_template_id text,
  sender_id text,
  created_by uuid NOT NULL REFERENCES auth.users(id),
  reviewed_by uuid REFERENCES auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.sms_marketing_consents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sms_campaigns ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sms_marketing_consents, public.sms_campaigns FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_sms_campaigns()
RETURNS SETOF public.sms_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN RAISE EXCEPTION 'Admin permission required'; END IF;
  RETURN QUERY SELECT * FROM public.sms_campaigns ORDER BY created_at DESC LIMIT 100;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_save_sms_campaign(
  p_title text, p_message text, p_audience text
) RETURNS public.sms_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
DECLARE v_row public.sms_campaigns;
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN RAISE EXCEPTION 'Admin permission required'; END IF;
  IF length(btrim(coalesce(p_title,''))) NOT BETWEEN 1 AND 120 THEN RAISE EXCEPTION 'Title must be 1-120 characters'; END IF;
  IF length(btrim(coalesce(p_message,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'Message must be 1-1000 characters'; END IF;
  IF p_audience NOT IN ('customer','driver','hotel') THEN RAISE EXCEPTION 'Invalid audience'; END IF;
  INSERT INTO public.sms_campaigns(title,message,audience,eligible_recipient_count,created_by)
  SELECT btrim(p_title),btrim(p_message),p_audience,
    (SELECT count(*)::integer FROM public.sms_marketing_consents c
      WHERE c.audience=p_audience AND c.consented=true AND c.revoked_at IS NULL
        AND c.consented_at IS NOT NULL AND length(regexp_replace(c.phone_e164,'[^0-9]','','g')) >= 10),
    auth.uid()
  RETURNING * INTO v_row;
  RETURN v_row;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_submit_sms_campaign(p_campaign_id uuid)
RETURNS public.sms_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
DECLARE v_row public.sms_campaigns;
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN RAISE EXCEPTION 'Admin permission required'; END IF;
  UPDATE public.sms_campaigns SET status='pending_review', updated_at=now()
  WHERE id=p_campaign_id AND status='draft' RETURNING * INTO v_row;
  IF NOT FOUND THEN RAISE EXCEPTION 'Draft campaign not found'; END IF;
  RETURN v_row;
END; $$;

REVOKE ALL ON FUNCTION public.admin_list_sms_campaigns() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_save_sms_campaign(text,text,text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_submit_sms_campaign(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_list_sms_campaigns() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_save_sms_campaign(text,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_submit_sms_campaign(uuid) TO authenticated;

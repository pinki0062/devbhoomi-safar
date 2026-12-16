-- Restrict SMS campaign RPCs to admins who hold the advertisements permission.
CREATE OR REPLACE FUNCTION public.admin_list_sms_campaigns()
RETURNS SETOF public.sms_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'SMS campaign permission required';
  END IF;
  RETURN QUERY SELECT * FROM public.sms_campaigns ORDER BY created_at DESC LIMIT 100;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_save_sms_campaign(
  p_title text, p_message text, p_audience text
) RETURNS public.sms_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private, pg_temp
AS $$
DECLARE v_row public.sms_campaigns;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'SMS campaign permission required';
  END IF;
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
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, private, pg_temp
AS $$
DECLARE v_row public.sms_campaigns;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'SMS campaign permission required';
  END IF;
  UPDATE public.sms_campaigns SET status='pending_review', updated_at=now()
  WHERE id=p_campaign_id AND status='draft' RETURNING * INTO v_row;
  IF NOT FOUND THEN RAISE EXCEPTION 'Draft campaign not found'; END IF;
  RETURN v_row;
END; $$;

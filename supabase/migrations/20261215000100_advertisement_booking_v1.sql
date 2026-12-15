-- Advertisement Booking v1.0
-- Additive only: preserves ads, advertisement_media, existing admin controls and home placements.
-- Apply only after review; this file is not applied to the live database by this commit.

CREATE TABLE IF NOT EXISTS public.advertisement_pricing (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  format text NOT NULL UNIQUE CHECK (format IN ('ticker','poster')),
  daily_min numeric(12,2) NOT NULL DEFAULT 1 CHECK (daily_min > 0),
  daily_max numeric(12,2) NOT NULL DEFAULT 100000 CHECK (daily_max >= daily_min),
  platform_fee_percent numeric(6,3) NOT NULL DEFAULT 0 CHECK (platform_fee_percent >= 0),
  gst_percent numeric(6,3) NOT NULL DEFAULT 0 CHECK (gst_percent >= 0),
  min_days integer NOT NULL DEFAULT 1 CHECK (min_days >= 1),
  max_days integer NOT NULL DEFAULT 30 CHECK (max_days >= min_days),
  active boolean NOT NULL DEFAULT false,
  updated_by uuid REFERENCES auth.users(id),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.advertisement_pricing ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS advertisement_pricing_public_read ON public.advertisement_pricing;
CREATE POLICY advertisement_pricing_public_read ON public.advertisement_pricing
FOR SELECT TO anon, authenticated USING (active = true);
DROP POLICY IF EXISTS advertisement_pricing_admin_all ON public.advertisement_pricing;
CREATE POLICY advertisement_pricing_admin_all ON public.advertisement_pricing
FOR ALL TO authenticated USING (private.admin_has_permission('advertisements'))
WITH CHECK (private.admin_has_permission('advertisements'));

DROP POLICY IF EXISTS advertiser_campaign_media_insert ON storage.objects;
CREATE POLICY advertiser_campaign_media_insert ON storage.objects
FOR INSERT TO authenticated WITH CHECK (
  bucket_id='advertisement-images'
  AND (storage.foldername(name))[1]='advertiser-campaigns'
  AND (storage.foldername(name))[2]=auth.uid()::text
);
DROP POLICY IF EXISTS advertiser_campaign_media_owner_read ON storage.objects;
CREATE POLICY advertiser_campaign_media_owner_read ON storage.objects
FOR SELECT TO authenticated USING (
  bucket_id='advertisement-images'
  AND (storage.foldername(name))[1]='advertiser-campaigns'
  AND (storage.foldername(name))[2]=auth.uid()::text
);

CREATE TABLE IF NOT EXISTS public.advertisement_campaigns (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advertiser_id uuid NOT NULL REFERENCES auth.users(id),
  ad_id uuid REFERENCES public.ads(id) ON DELETE SET NULL,
  format text NOT NULL CHECK (format IN ('ticker','poster')),
  title text NOT NULL CHECK (length(trim(title)) BETWEEN 2 AND 100),
  message text NOT NULL CHECK (length(trim(message)) BETWEEN 2 AND 2000),
  media_storage_path text,
  daily_budget numeric(12,2) NOT NULL CHECK (daily_budget > 0),
  duration_days integer NOT NULL CHECK (duration_days BETWEEN 1 AND 90),
  subtotal numeric(12,2) NOT NULL CHECK (subtotal > 0),
  platform_fee numeric(12,2) NOT NULL DEFAULT 0 CHECK (platform_fee >= 0),
  tax_amount numeric(12,2) NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  start_at timestamptz,
  end_at timestamptz,
  payment_status text NOT NULL DEFAULT 'unpaid' CHECK (payment_status IN ('unpaid','pending','paid','failed','refunded')),
  approval_status text NOT NULL DEFAULT 'pending' CHECK (approval_status IN ('pending','approved','rejected','paused')),
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ad_campaign_format_media_check CHECK (
    (format = 'ticker' AND media_storage_path IS NULL) OR
    (format = 'poster' AND media_storage_path IS NOT NULL)
  )
);
CREATE INDEX IF NOT EXISTS advertisement_campaigns_advertiser_created_idx
ON public.advertisement_campaigns(advertiser_id, created_at DESC);
CREATE INDEX IF NOT EXISTS advertisement_campaigns_review_idx
ON public.advertisement_campaigns(approval_status, payment_status, created_at DESC);
ALTER TABLE public.advertisement_campaigns ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS advertisement_campaigns_owner_read ON public.advertisement_campaigns;
CREATE POLICY advertisement_campaigns_owner_read ON public.advertisement_campaigns
FOR SELECT TO authenticated USING (advertiser_id = (select auth.uid()));
DROP POLICY IF EXISTS advertisement_campaigns_admin_read ON public.advertisement_campaigns;
CREATE POLICY advertisement_campaigns_admin_read ON public.advertisement_campaigns
FOR SELECT TO authenticated USING (private.admin_has_permission('advertisements'));

CREATE TABLE IF NOT EXISTS public.advertisement_campaign_payment_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id uuid NOT NULL REFERENCES public.advertisement_campaigns(id) ON DELETE CASCADE,
  provider text NOT NULL CHECK (provider IN ('razorpay','cashfree')),
  provider_order_id text UNIQUE,
  provider_payment_id text UNIQUE,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  currency text NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  status text NOT NULL DEFAULT 'created' CHECK (status IN ('created','authorized','captured','failed','refunded')),
  provider_payload jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  verified_at timestamptz
);
ALTER TABLE public.advertisement_campaign_payment_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS advertisement_campaign_payment_owner_read ON public.advertisement_campaign_payment_events;
CREATE POLICY advertisement_campaign_payment_owner_read ON public.advertisement_campaign_payment_events
FOR SELECT TO authenticated USING (
  EXISTS (SELECT 1 FROM public.advertisement_campaigns c
    WHERE c.id = campaign_id AND c.advertiser_id = (select auth.uid()))
);
DROP POLICY IF EXISTS advertisement_campaign_payment_admin_read ON public.advertisement_campaign_payment_events;
CREATE POLICY advertisement_campaign_payment_admin_read ON public.advertisement_campaign_payment_events
FOR SELECT TO authenticated USING (private.admin_has_permission('advertisements'));

CREATE OR REPLACE FUNCTION public.advertiser_create_campaign(
  p_format text, p_title text, p_message text, p_media_storage_path text,
  p_daily_budget numeric, p_duration_days integer
) RETURNS public.advertisement_campaigns
LANGUAGE plpgsql SECURITY INVOKER SET search_path = public, pg_temp
AS $$
DECLARE v_price public.advertisement_pricing%ROWTYPE;
DECLARE v_subtotal numeric(12,2); v_fee numeric(12,2); v_tax numeric(12,2);
DECLARE v_campaign public.advertisement_campaigns%ROWTYPE;
DECLARE v_ad_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_format NOT IN ('ticker','poster') THEN RAISE EXCEPTION 'Invalid ad format'; END IF;
  IF p_format = 'ticker' AND nullif(trim(coalesce(p_media_storage_path,'')),'') IS NOT NULL THEN
    RAISE EXCEPTION 'Text ticker does not accept media';
  END IF;
  IF p_format = 'poster' AND nullif(trim(coalesce(p_media_storage_path,'')),'') IS NULL THEN
    RAISE EXCEPTION 'Poster image/video is required';
  END IF;
  SELECT * INTO v_price FROM public.advertisement_pricing
    WHERE format=p_format AND active=true LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'This advertisement package is not available yet'; END IF;
  IF p_daily_budget < v_price.daily_min OR p_daily_budget > v_price.daily_max
     OR p_duration_days < v_price.min_days OR p_duration_days > v_price.max_days THEN
    RAISE EXCEPTION 'Budget or duration is outside Admin limits';
  END IF;
  IF length(trim(coalesce(p_title,''))) NOT BETWEEN 2 AND 100
     OR length(trim(coalesce(p_message,''))) NOT BETWEEN 2 AND 2000 THEN
    RAISE EXCEPTION 'Title or advertisement text is invalid';
  END IF;
  v_subtotal := round(p_daily_budget * p_duration_days,2);
  v_fee := round(v_subtotal * v_price.platform_fee_percent / 100,2);
  v_tax := round((v_subtotal + v_fee) * v_price.gst_percent / 100,2);
  INSERT INTO public.ads(advertiser_type,title,image_path,message,start_at,end_at,active,approval_status,placement)
  VALUES('partner',trim(p_title),NULL,trim(p_message),NULL,NULL,false,'pending',
    CASE WHEN p_format='ticker' THEN 'partner_ticker' ELSE 'poster' END)
  RETURNING id INTO v_ad_id;
  INSERT INTO public.advertisement_campaigns(
    advertiser_id,ad_id,format,title,message,media_storage_path,daily_budget,duration_days,
    subtotal,platform_fee,tax_amount,total_amount,payment_status,approval_status
  ) VALUES (
    auth.uid(),v_ad_id,p_format,trim(p_title),trim(p_message),nullif(trim(p_media_storage_path),''),
    p_daily_budget,p_duration_days,v_subtotal,v_fee,v_tax,v_subtotal+v_fee+v_tax,'unpaid','pending'
  ) RETURNING * INTO v_campaign;
  RETURN v_campaign;
END;
$$;
REVOKE ALL ON FUNCTION public.advertiser_create_campaign(text,text,text,text,numeric,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.advertiser_create_campaign(text,text,text,text,numeric,integer) TO authenticated;

-- Payment status must be updated only by a verified server-side gateway webhook.
-- Approval must require payment_status='paid'; the client cannot mark a campaign paid.
CREATE OR REPLACE FUNCTION public.admin_review_advertisement_campaign(
  p_campaign_id uuid, p_decision text, p_rejection_reason text DEFAULT NULL
) RETURNS boolean
LANGUAGE plpgsql SECURITY INVOKER SET search_path = public, pg_temp
AS $$
DECLARE v public.advertisement_campaigns%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN RAISE EXCEPTION 'Advertisement permission required'; END IF;
  SELECT * INTO v FROM public.advertisement_campaigns WHERE id=p_campaign_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Campaign not found'; END IF;
  IF p_decision NOT IN ('approved','rejected','paused') THEN RAISE EXCEPTION 'Invalid decision'; END IF;
  IF p_decision='approved' AND v.payment_status <> 'paid' THEN
    RAISE EXCEPTION 'Verified payment is required before approval';
  END IF;
  UPDATE public.advertisement_campaigns SET approval_status=p_decision,
    rejection_reason=CASE WHEN p_decision='rejected' THEN nullif(trim(p_rejection_reason),'') ELSE NULL END,
    start_at=CASE WHEN p_decision='approved' THEN now() ELSE start_at END,
    end_at=CASE WHEN p_decision='approved' THEN now() + make_interval(days => duration_days) ELSE end_at END,
    updated_at=now()
  WHERE id=p_campaign_id;
  UPDATE public.ads SET approval_status=CASE WHEN p_decision='paused' THEN 'approved' ELSE p_decision END,
    active=(p_decision='approved'),
    start_at=CASE WHEN p_decision='approved' THEN now() ELSE start_at END,
    end_at=CASE WHEN p_decision='approved' THEN now() + make_interval(days => v.duration_days) ELSE end_at END
  WHERE id=v.ad_id;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_review_advertisement_campaign(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_advertisement_campaign(uuid,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_advertisement_campaigns()
RETURNS SETOF public.advertisement_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required';
  END IF;
  RETURN QUERY SELECT * FROM public.advertisement_campaigns ORDER BY created_at DESC LIMIT 200;
END;
$$;
CREATE OR REPLACE FUNCTION public.admin_set_advertisement_pricing(
  p_format text,p_daily_min numeric,p_daily_max numeric,p_platform_fee_percent numeric,
  p_gst_percent numeric,p_min_days integer,p_max_days integer,p_active boolean
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required';
  END IF;
  IF p_format NOT IN ('ticker','poster') OR p_daily_min<=0 OR p_daily_max<p_daily_min
     OR p_platform_fee_percent<0 OR p_gst_percent<0 OR p_min_days<1 OR p_max_days<p_min_days THEN
    RAISE EXCEPTION 'Invalid advertisement pricing values';
  END IF;
  INSERT INTO public.advertisement_pricing(format,daily_min,daily_max,platform_fee_percent,gst_percent,min_days,max_days,active,updated_by,updated_at)
  VALUES(p_format,p_daily_min,p_daily_max,p_platform_fee_percent,p_gst_percent,p_min_days,p_max_days,p_active,auth.uid(),now())
  ON CONFLICT(format) DO UPDATE SET daily_min=EXCLUDED.daily_min,daily_max=EXCLUDED.daily_max,
    platform_fee_percent=EXCLUDED.platform_fee_percent,gst_percent=EXCLUDED.gst_percent,
    min_days=EXCLUDED.min_days,max_days=EXCLUDED.max_days,active=EXCLUDED.active,
    updated_by=auth.uid(),updated_at=now();
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_advertisement_campaigns() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_set_advertisement_pricing(text,numeric,numeric,numeric,numeric,integer,integer,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_advertisement_campaigns() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_advertisement_pricing(text,numeric,numeric,numeric,numeric,integer,integer,boolean) TO authenticated;

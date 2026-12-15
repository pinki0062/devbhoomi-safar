-- Admin-controlled fixed-duration advertisement packages and automatic GST.
-- Zero is a valid launch price: a zero package produces zero GST and zero payable.

CREATE TABLE IF NOT EXISTS public.advertisement_package_rates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  format text NOT NULL CHECK (format IN ('ticker','poster')),
  duration_days integer NOT NULL CHECK (duration_days BETWEEN 1 AND 90),
  package_price numeric(12,2) NOT NULL DEFAULT 0 CHECK (package_price >= 0),
  gst_percent numeric(6,3) NOT NULL DEFAULT 0 CHECK (gst_percent >= 0),
  active boolean NOT NULL DEFAULT true,
  updated_by uuid REFERENCES auth.users(id),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(format,duration_days)
);
ALTER TABLE public.advertisement_package_rates ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS advertisement_package_rates_public_read ON public.advertisement_package_rates;
CREATE POLICY advertisement_package_rates_public_read ON public.advertisement_package_rates
FOR SELECT TO anon,authenticated USING (active=true);
DROP POLICY IF EXISTS advertisement_package_rates_admin_all ON public.advertisement_package_rates;
CREATE POLICY advertisement_package_rates_admin_all ON public.advertisement_package_rates
FOR ALL TO authenticated USING (private.admin_has_permission('advertisements'))
WITH CHECK (private.admin_has_permission('advertisements'));

-- Existing campaign columns must accept a free package (₹0).
ALTER TABLE public.advertisement_campaigns DROP CONSTRAINT IF EXISTS advertisement_campaigns_daily_budget_check;
ALTER TABLE public.advertisement_campaigns DROP CONSTRAINT IF EXISTS advertisement_campaigns_subtotal_check;
ALTER TABLE public.advertisement_campaigns DROP CONSTRAINT IF EXISTS advertisement_campaigns_total_amount_check;
ALTER TABLE public.advertisement_campaigns ADD CONSTRAINT advertisement_campaigns_daily_budget_nonnegative CHECK (daily_budget >= 0);
ALTER TABLE public.advertisement_campaigns ADD CONSTRAINT advertisement_campaigns_subtotal_nonnegative CHECK (subtotal >= 0);
ALTER TABLE public.advertisement_campaigns ADD CONSTRAINT advertisement_campaigns_total_nonnegative CHECK (total_amount >= 0);

CREATE OR REPLACE FUNCTION public.admin_set_advertisement_package_rate(
  p_format text,p_duration_days integer,p_package_price numeric,p_gst_percent numeric,p_active boolean DEFAULT true
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required';
  END IF;
  IF p_format NOT IN ('ticker','poster') OR p_duration_days NOT BETWEEN 1 AND 90
     OR p_package_price < 0 OR p_gst_percent < 0 OR p_gst_percent > 100 THEN
    RAISE EXCEPTION 'Invalid advertisement package rate';
  END IF;
  INSERT INTO public.advertisement_package_rates(format,duration_days,package_price,gst_percent,active,updated_by,updated_at)
  VALUES(p_format,p_duration_days,p_package_price,p_gst_percent,coalesce(p_active,true),auth.uid(),now())
  ON CONFLICT(format,duration_days) DO UPDATE SET
    package_price=EXCLUDED.package_price,gst_percent=EXCLUDED.gst_percent,
    active=EXCLUDED.active,updated_by=auth.uid(),updated_at=now();
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.advertiser_create_campaign_v2(
  p_format text,p_title text,p_message text,p_media_storage_path text,
  p_media_type text,p_mime_type text,p_file_name text,p_size_bytes bigint,
  p_duration_days integer
) RETURNS public.advertisement_campaigns
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE v_rate public.advertisement_package_rates%ROWTYPE;
DECLARE v_subtotal numeric(12,2); v_tax numeric(12,2); v_total numeric(12,2);
DECLARE v_ad_id uuid; v_campaign public.advertisement_campaigns%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_format NOT IN ('ticker','poster') OR p_duration_days NOT BETWEEN 1 AND 90 THEN
    RAISE EXCEPTION 'Invalid advertisement package';
  END IF;
  IF length(trim(coalesce(p_title,''))) NOT BETWEEN 2 AND 100
     OR length(trim(coalesce(p_message,''))) NOT BETWEEN 2 AND 2000 THEN
    RAISE EXCEPTION 'Title or advertisement text is invalid';
  END IF;
  IF p_format='ticker' AND nullif(trim(coalesce(p_media_storage_path,'')),'') IS NOT NULL THEN
    RAISE EXCEPTION 'Text ticker does not accept media';
  END IF;
  IF p_format='poster' AND (
    nullif(trim(coalesce(p_media_storage_path,'')),'') IS NULL
    OR split_part(p_media_storage_path,'/',1)<>'advertiser-campaigns'
    OR split_part(p_media_storage_path,'/',2)<>auth.uid()::text
    OR coalesce(p_media_type,'') NOT IN ('image','video') OR p_size_bytes IS NULL
    OR p_size_bytes NOT BETWEEN 1 AND 52428800
    OR nullif(trim(coalesce(p_mime_type,'')),'') IS NULL
    OR (p_media_type='image' AND p_mime_type NOT LIKE 'image/%')
    OR (p_media_type='video' AND p_mime_type NOT LIKE 'video/%')
    OR nullif(trim(coalesce(p_file_name,'')),'') IS NULL
  ) THEN RAISE EXCEPTION 'Valid poster media is required'; END IF;

  SELECT * INTO v_rate FROM public.advertisement_package_rates
  WHERE format=p_format AND duration_days=p_duration_days AND active=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'This duration is not currently offered by Admin'; END IF;
  IF v_rate.gst_percent < 0 OR v_rate.gst_percent > 100 THEN RAISE EXCEPTION 'Invalid GST rate'; END IF;

  v_subtotal := v_rate.package_price;
  v_tax := round(v_subtotal * v_rate.gst_percent / 100,2);
  v_total := v_subtotal + v_tax;

  INSERT INTO public.ads(advertiser_type,title,image_path,message,start_at,end_at,active,approval_status,placement)
  VALUES('partner',trim(p_title),CASE WHEN p_format='poster' THEN p_media_storage_path ELSE NULL END,
    trim(p_message),NULL,NULL,false,'pending',
    CASE WHEN p_format='ticker' THEN 'partner_ticker' ELSE 'poster' END)
  RETURNING id INTO v_ad_id;

  IF p_format='poster' THEN
    INSERT INTO public.advertisement_media(ad_id,storage_path,media_type,mime_type,file_name,size_bytes,sort_order)
    VALUES(v_ad_id,p_media_storage_path,p_media_type,p_mime_type,p_file_name,p_size_bytes,0);
  END IF;

  INSERT INTO public.advertisement_campaigns(
    advertiser_id,ad_id,format,title,message,media_storage_path,daily_budget,duration_days,
    subtotal,platform_fee,tax_amount,total_amount,payment_status,approval_status
  ) VALUES (
    auth.uid(),v_ad_id,p_format,trim(p_title),trim(p_message),nullif(trim(p_media_storage_path),''),
    round(v_subtotal/p_duration_days,2),
    p_duration_days,v_subtotal,0,v_tax,v_total,
    CASE WHEN v_total=0 THEN 'waived' ELSE 'unpaid' END,'pending'
  ) RETURNING * INTO v_campaign;
  RETURN v_campaign;
END;
$$;
REVOKE ALL ON FUNCTION public.advertiser_create_campaign_v2(text,text,text,text,text,text,text,bigint,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.advertiser_create_campaign_v2(text,text,text,text,text,text,text,bigint,integer) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_advertisement_package_rate(text,integer,numeric,numeric,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_advertisement_package_rate(text,integer,numeric,numeric,boolean) TO authenticated;

-- A free campaign is recorded as waived, never falsely as a captured payment.
ALTER TABLE public.advertisement_campaigns
  DROP CONSTRAINT IF EXISTS advertisement_campaigns_payment_status_check;
ALTER TABLE public.advertisement_campaigns
  ADD CONSTRAINT advertisement_campaigns_payment_status_check
  CHECK (payment_status IN ('unpaid','pending','paid','waived','failed','refunded'));
ALTER TABLE public.advertisement_campaigns
  DROP CONSTRAINT IF EXISTS advertisement_campaigns_zero_total_payment_state_check;
ALTER TABLE public.advertisement_campaigns
  ADD CONSTRAINT advertisement_campaigns_zero_total_payment_state_check
  CHECK (
    (total_amount = 0 AND payment_status = 'waived')
    OR (total_amount > 0 AND payment_status <> 'waived')
  );

-- Explicit API grants paired with the RLS policies above.
GRANT SELECT ON public.advertisement_package_rates TO anon, authenticated;
GRANT SELECT ON public.advertisement_campaigns TO authenticated;
GRANT SELECT ON public.advertisement_campaign_payment_events TO authenticated;

-- Admin-managed advertisements. Ads are inactive until an active admin approves them.
-- Assumes the existing public.admin_accounts(user_id, active, admin_level) and public.ads table.

CREATE OR REPLACE FUNCTION public.is_active_devbhoomi_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_accounts aa
    WHERE aa.user_id = auth.uid() AND aa.active = true
  );
$$;

CREATE OR REPLACE FUNCTION public.admin_list_ads()
RETURNS SETOF public.ads
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  RETURN QUERY SELECT * FROM public.ads ORDER BY created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_create_ad(
  p_advertiser_type text,
  p_title text,
  p_image_path text,
  p_message text,
  p_start_at timestamptz,
  p_end_at timestamptz
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE v_id uuid;
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF coalesce(trim(p_title), '') = '' OR coalesce(trim(p_advertiser_type), '') = '' THEN
    RAISE EXCEPTION 'Advertisement title and type are required';
  END IF;
  IF p_end_at <= p_start_at THEN
    RAISE EXCEPTION 'Advertisement end must be after start';
  END IF;
  INSERT INTO public.ads (
    advertiser_type, title, image_path, message, start_at, end_at,
    active, approval_status
  ) VALUES (
    p_advertiser_type, trim(p_title), nullif(trim(p_image_path), ''),
    nullif(trim(p_message), ''), p_start_at, p_end_at, false, 'pending'
  ) RETURNING id INTO v_id;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_ad_status(p_ad_id uuid, p_status text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF p_status NOT IN ('approved', 'rejected', 'paused') THEN
    RAISE EXCEPTION 'Invalid advertisement status';
  END IF;
  UPDATE public.ads
  SET approval_status = CASE WHEN p_status = 'paused' THEN approval_status ELSE p_status END,
      active = (p_status = 'approved')
  WHERE id = p_ad_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Advertisement not found'; END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_ads() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_create_ad(text,text,text,text,timestamptz,timestamptz) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_ad_status(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_list_ads() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_ad(text,text,text,text,timestamptz,timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_ad_status(uuid,text) TO authenticated;

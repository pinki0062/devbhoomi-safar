-- Secure permanent deletion for one advertisement, including its media rows.
CREATE OR REPLACE FUNCTION public.admin_delete_advertisement(p_ad_id uuid)
RETURNS text[]
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE v_paths text[];
BEGIN
  IF NOT public.is_active_devbhoomi_admin() THEN
    RAISE EXCEPTION 'Admin permission required';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.ads WHERE id = p_ad_id) THEN
    RAISE EXCEPTION 'Advertisement not found';
  END IF;
  SELECT coalesce(array_agg(storage_path), ARRAY[]::text[])
    INTO v_paths FROM public.advertisement_media WHERE ad_id = p_ad_id;
  DELETE FROM public.advertisement_media WHERE ad_id = p_ad_id;
  DELETE FROM public.ads WHERE id = p_ad_id;
  RETURN v_paths;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_delete_advertisement(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_delete_advertisement(uuid) TO authenticated;

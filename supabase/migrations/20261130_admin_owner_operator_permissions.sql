-- Owner-managed Admin/Operator accounts.
-- Apply only after confirming admin_accounts(user_id, admin_level, active) exists.
-- Existing legacy admin RPCs still need per-action permission checks before production launch.

ALTER TABLE public.admin_accounts
  ADD COLUMN IF NOT EXISTS permission_set jsonb NOT NULL DEFAULT '[]'::jsonb;

CREATE OR REPLACE FUNCTION public.admin_owner_required()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_accounts a
    WHERE a.user_id = auth.uid() AND a.active = true AND lower(a.admin_level::text) = 'owner'
  );
$$;

CREATE OR REPLACE FUNCTION public.admin_owner_list_accounts()
RETURNS TABLE(user_id uuid, admin_level text, active boolean, permission_set jsonb)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.admin_owner_required() THEN
    RAISE EXCEPTION 'Owner permission required';
  END IF;
  RETURN QUERY
    SELECT a.user_id, a.admin_level::text, a.active, a.permission_set
    FROM public.admin_accounts a
    ORDER BY lower(a.admin_level::text), a.user_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_owner_upsert_operator(
  p_user_id uuid,
  p_permission_set jsonb,
  p_active boolean DEFAULT true
)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  allowed text[] := ARRAY['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints','advertisements','fare_management','reports'];
  requested text[];
BEGIN
  IF NOT public.admin_owner_required() THEN
    RAISE EXCEPTION 'Owner permission required';
  END IF;
  IF p_user_id IS NULL OR p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'A different registered user ID is required';
  END IF;
  IF jsonb_typeof(coalesce(p_permission_set, '[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'permission_set must be a JSON array';
  END IF;
  SELECT coalesce(array_agg(value), ARRAY[]::text[]) INTO requested
  FROM jsonb_array_elements_text(coalesce(p_permission_set, '[]'::jsonb)) AS t(value);
  IF EXISTS (SELECT 1 FROM unnest(requested) p WHERE NOT (p = ANY(allowed))) THEN
    RAISE EXCEPTION 'Unknown operator permission';
  END IF;
  IF EXISTS (SELECT 1 FROM public.admin_accounts a WHERE a.user_id = p_user_id AND lower(a.admin_level::text) = 'owner') THEN
    RAISE EXCEPTION 'Owner account cannot be changed as an Operator';
  END IF;
  INSERT INTO public.admin_accounts(user_id, admin_level, active, permission_set)
  VALUES (p_user_id, 'Operator', coalesce(p_active, true), to_jsonb(requested))
  ON CONFLICT (user_id) DO UPDATE
    SET admin_level = 'Operator', active = excluded.active, permission_set = excluded.permission_set;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_owner_set_operator_active(p_user_id uuid, p_active boolean)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.admin_owner_required() THEN
    RAISE EXCEPTION 'Owner permission required';
  END IF;
  UPDATE public.admin_accounts
    SET active = p_active
    WHERE user_id = p_user_id AND lower(admin_level::text) = 'operator';
  IF NOT FOUND THEN RAISE EXCEPTION 'Operator account not found'; END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_owner_required() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_owner_list_accounts() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_owner_upsert_operator(uuid,jsonb,boolean) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_owner_set_operator_active(uuid,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_owner_list_accounts() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_owner_upsert_operator(uuid,jsonb,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_owner_set_operator_active(uuid,boolean) TO authenticated;

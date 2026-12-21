-- Normalize Admin role comparisons and writes to the canonical lowercase values.
-- This is a source-only migration for the isolated Admin feature branch.
-- Do not apply to Production or any live database without separate approval.

CREATE OR REPLACE FUNCTION private.admin_has_permission(p_permission text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.admin_accounts aa
      WHERE aa.user_id = auth.uid()
        AND aa.active = true
        AND (
          lower(aa.admin_level::text) = 'owner'
          OR (
            lower(aa.admin_level::text) = 'operator'
            AND jsonb_typeof(aa.permission_set) = 'array'
            AND aa.permission_set ? p_permission
          )
        )
    );
$$;
REVOKE ALL ON FUNCTION private.admin_has_permission(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.admin_has_permission(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_my_admin_access()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
    'admin_level', lower(aa.admin_level::text),
    'active', aa.active,
    'permissions', CASE
      WHEN lower(aa.admin_level::text) = 'owner' THEN '["*"]'::jsonb
      WHEN jsonb_typeof(aa.permission_set) = 'array' THEN aa.permission_set
      ELSE '[]'::jsonb
    END
  )
  FROM public.admin_accounts aa
  WHERE aa.user_id = auth.uid()
    AND aa.active = true
  LIMIT 1;
$$;
REVOKE ALL ON FUNCTION public.get_my_admin_access() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_admin_access() TO authenticated;

CREATE OR REPLACE FUNCTION public.is_devboomi_owner()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.admin_accounts aa
    WHERE aa.user_id = auth.uid()
      AND aa.active = true
      AND lower(aa.admin_level::text) = 'owner'
  );
$$;
REVOKE ALL ON FUNCTION public.is_devboomi_owner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_devboomi_owner() TO authenticated;

-- Canonical Owner-only list RPC used by the Admin Operator management UI.
CREATE OR REPLACE FUNCTION public.owner_list_operator_accounts()
RETURNS TABLE(user_id uuid, admin_level text, active boolean, permission_set jsonb)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_accounts owner_account
    WHERE owner_account.user_id = auth.uid()
      AND owner_account.active = true
      AND lower(owner_account.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Only Owner can list admin accounts' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
    SELECT aa.user_id, lower(aa.admin_level::text), aa.active, aa.permission_set
    FROM public.admin_accounts aa
    WHERE lower(aa.admin_level::text) = 'operator'
    ORDER BY aa.created_at, aa.user_id;
END;
$$;
REVOKE ALL ON FUNCTION public.owner_list_operator_accounts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_list_operator_accounts() TO authenticated;

-- The app's canonical Owner RPC. Keep role storage lowercase consistently.
CREATE OR REPLACE FUNCTION public.owner_upsert_operator(
  p_operator_id uuid,
  p_permissions jsonb,
  p_active boolean DEFAULT true
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_old jsonb;
  v_allowed constant text[] := ARRAY[
    'driver_verification','hotel_verification','hotel_media_review','hotel_support',
    'booking_management','complaints','advertisements','fare_management',
    'service_area_management','tourism_management','tour_operator_verification',
    'reports','finance','security_deposit_manage','payment_reports'
  ];
  v_item text;
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_accounts owner_account
    WHERE owner_account.user_id = auth.uid()
      AND owner_account.active = true
      AND lower(owner_account.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Only Owner can manage Operator accounts' USING ERRCODE = '42501';
  END IF;
  IF p_operator_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id = p_operator_id
  ) THEN
    RAISE EXCEPTION 'Valid existing user account required';
  END IF;
  IF jsonb_typeof(p_permissions) <> 'array' THEN
    RAISE EXCEPTION 'Permissions must be a JSON array';
  END IF;
  FOR v_item IN SELECT jsonb_array_elements_text(p_permissions) LOOP
    IF NOT (v_item = ANY(v_allowed)) THEN
      RAISE EXCEPTION 'Unknown permission: %', v_item;
    END IF;
  END LOOP;
  IF EXISTS (
    SELECT 1 FROM public.admin_accounts
    WHERE user_id = p_operator_id AND lower(admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Owner account cannot be changed as Operator';
  END IF;

  SELECT permission_set INTO v_old
  FROM public.admin_accounts
  WHERE user_id = p_operator_id AND lower(admin_level::text) = 'operator'
  FOR UPDATE;

  INSERT INTO public.admin_accounts(user_id,admin_level,active,created_by,permission_set)
  VALUES(p_operator_id,'operator',coalesce(p_active,true),auth.uid(),p_permissions)
  ON CONFLICT(user_id) DO UPDATE
    SET admin_level = 'operator',
        active = EXCLUDED.active,
        permission_set = EXCLUDED.permission_set;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'operator_permissions_updated','admin_account',p_operator_id,
    jsonb_build_object(
      'old_permissions',coalesce(v_old,'[]'::jsonb),
      'new_permissions',p_permissions,
      'active',coalesce(p_active,true),
      'role_value_normalized','operator'
    ));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.owner_upsert_operator(uuid,jsonb,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_upsert_operator(uuid,jsonb,boolean) TO authenticated;

-- Keep the legacy alias safe too; no active app client should depend on it.
CREATE OR REPLACE FUNCTION public.admin_owner_upsert_operator(
  p_user_id uuid,
  p_permission_set jsonb,
  p_active boolean DEFAULT true
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_allowed constant text[] := ARRAY[
    'driver_verification','hotel_verification','hotel_media_review','hotel_support',
    'booking_management','complaints','advertisements','fare_management',
    'service_area_management','tourism_management','tour_operator_verification',
    'reports','finance','security_deposit_manage','payment_reports'
  ];
  v_requested text[];
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_accounts owner_account
    WHERE owner_account.user_id = auth.uid()
      AND owner_account.active = true
      AND lower(owner_account.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Owner permission required' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL OR p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'A different registered user ID is required';
  END IF;
  IF jsonb_typeof(coalesce(p_permission_set,'[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'permission_set must be a JSON array';
  END IF;
  SELECT coalesce(array_agg(value),ARRAY[]::text[])
    INTO v_requested
  FROM jsonb_array_elements_text(coalesce(p_permission_set,'[]'::jsonb)) AS t(value);
  IF EXISTS (SELECT 1 FROM unnest(v_requested) p WHERE NOT (p = ANY(v_allowed))) THEN
    RAISE EXCEPTION 'Unknown operator permission';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.admin_accounts a
    WHERE a.user_id = p_user_id AND lower(a.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Owner account cannot be changed as an Operator';
  END IF;

  INSERT INTO public.admin_accounts(user_id,admin_level,active,permission_set)
  VALUES(p_user_id,'operator',coalesce(p_active,true),to_jsonb(v_requested))
  ON CONFLICT(user_id) DO UPDATE
    SET admin_level = 'operator',
        active = EXCLUDED.active,
        permission_set = EXCLUDED.permission_set;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_owner_upsert_operator(uuid,jsonb,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_owner_upsert_operator(uuid,jsonb,boolean) TO authenticated;


-- Canonical UI RPC name used by src/services/backend.js.
-- Keep this alias Owner-only and normalize the role comparison.
CREATE OR REPLACE FUNCTION public.owner_set_operator_active(
  p_operator_id uuid,
  p_active boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.admin_accounts owner_account
    WHERE owner_account.user_id = auth.uid()
      AND owner_account.active = true
      AND lower(owner_account.admin_level::text) = 'owner'
  ) THEN
    RAISE EXCEPTION 'Only Owner can manage Operator accounts' USING ERRCODE = '42501';
  END IF;
  IF p_operator_id IS NULL OR p_active IS NULL THEN
    RAISE EXCEPTION 'Valid Operator ID and active status are required';
  END IF;
  UPDATE public.admin_accounts
     SET active = p_active
   WHERE user_id = p_operator_id
     AND lower(admin_level::text) = 'operator';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Operator account not found';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'operator_active_status_updated','admin_account',p_operator_id,
    jsonb_build_object('active',p_active));
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.owner_set_operator_active(uuid,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_set_operator_active(uuid,boolean) TO authenticated;

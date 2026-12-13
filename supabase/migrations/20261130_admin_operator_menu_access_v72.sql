-- Return only the signed-in user's active Admin role and menu permissions.
-- UI uses this for navigation visibility; backend RPC/RLS remains authoritative.
CREATE OR REPLACE FUNCTION public.get_my_admin_access()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
  SELECT jsonb_build_object(
    'admin_level', aa.admin_level,
    'active', aa.active,
    'permissions', CASE
      WHEN aa.admin_level = 'owner' THEN '["*"]'::jsonb
      WHEN jsonb_typeof(aa.permission_set) = 'array' THEN aa.permission_set
      ELSE '[]'::jsonb
    END
  )
  FROM public.admin_accounts aa
  WHERE aa.user_id = auth.uid() AND aa.active = true
  LIMIT 1;
$$;
REVOKE ALL ON FUNCTION public.get_my_admin_access() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_my_admin_access() TO authenticated;

-- Resolve an already-registered Auth user for a phone number that NaCaller
-- has verified. This function is server-only; it never exposes auth.users.
CREATE OR REPLACE FUNCTION public.nacaller_lookup_auth_user(p_phone text)
RETURNS TABLE(user_id uuid, email text, user_phone text, email_confirmed_at timestamptz, is_admin boolean)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $$
DECLARE
  v_phone text;
BEGIN
  v_phone := right(regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g'), 10);
  IF v_phone !~ '^[6-9][0-9]{9}$' THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.email::text,
    u.phone::text,
    u.email_confirmed_at,
    (
      EXISTS (
        SELECT 1 FROM public.admin_accounts aa
        WHERE aa.user_id = u.id AND aa.active = true
      )
      OR EXISTS (
        SELECT 1 FROM public.user_roles ur
        WHERE ur.user_id = u.id AND ur.role = 'admin'
      )
    ) AS is_admin
  FROM auth.users u
  LEFT JOIN public.profiles p ON p.id = u.id
  WHERE right(regexp_replace(coalesce(u.phone, p.phone, ''), '[^0-9]', '', 'g'), 10) = v_phone
  ORDER BY u.created_at ASC
  LIMIT 2;
END;
$$;

REVOKE ALL ON FUNCTION public.nacaller_lookup_auth_user(text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.nacaller_lookup_auth_user(text)
  TO service_role;

COMMENT ON FUNCTION public.nacaller_lookup_auth_user(text) IS
  'Server-only NaCaller session bridge lookup. Reject ambiguous results and never permit Admin accounts through phone onboarding.';

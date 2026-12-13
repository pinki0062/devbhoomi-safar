-- v300: Admin registry for Driver, Hotel Owner and Vehicle Owner subscriptions.
-- Read-only reporting: payment verification and activation remain separate explicit actions.
CREATE OR REPLACE FUNCTION public.admin_list_partner_subscriptions()
RETURNS TABLE (
  partner_user_id uuid,
  partner_type text,
  partner_name text,
  phone text,
  status text,
  plan_id text,
  trial_ends_at timestamptz,
  current_period_end timestamptz,
  exempt_by_admin boolean
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='public','pg_temp' AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id=auth.uid() AND role IN ('owner','admin')
  ) THEN
    RAISE EXCEPTION 'Owner/Admin permission required';
  END IF;

  RETURN QUERY
  SELECT ps.partner_user_id,
         ps.partner_type,
         COALESCE(NULLIF(p.full_name,''), NULLIF(u.raw_user_meta_data->>'full_name',''), 'Partner') AS partner_name,
         u.phone,
         CASE
           WHEN ps.exempt_by_admin THEN 'exempt'
           WHEN ps.status='trialing' AND ps.trial_ends_at<=now() THEN 'expired'
           WHEN ps.status='active' AND ps.current_period_end<=now() THEN 'expired'
           ELSE ps.status
         END AS status,
         ps.plan_id,
         ps.trial_ends_at,
         ps.current_period_end,
         ps.exempt_by_admin
  FROM public.partner_subscriptions ps
  LEFT JOIN public.profiles p ON p.id=ps.partner_user_id
  LEFT JOIN auth.users u ON u.id=ps.partner_user_id
  ORDER BY ps.updated_at DESC;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_list_partner_subscriptions() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_partner_subscriptions() TO authenticated;

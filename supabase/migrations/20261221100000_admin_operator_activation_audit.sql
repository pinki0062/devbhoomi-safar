-- Add an immutable audit record whenever an Owner activates or deactivates an Operator.
-- Source-only until explicitly reviewed and approved for the staging database.

CREATE OR REPLACE FUNCTION public.admin_owner_set_operator_active(
  p_user_id uuid,
  p_active boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
DECLARE
  v_old_active boolean;
BEGIN
  IF auth.uid() IS NULL OR NOT public.admin_owner_required() THEN
    RAISE EXCEPTION 'Owner permission required' USING ERRCODE = '42501';
  END IF;

  IF p_user_id IS NULL OR p_active IS NULL OR p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'Valid Operator ID and active status are required';
  END IF;

  SELECT active
    INTO v_old_active
    FROM public.admin_accounts
   WHERE user_id = p_user_id
     AND lower(admin_level::text) = 'operator'
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Operator account not found';
  END IF;

  UPDATE public.admin_accounts
     SET active = p_active
   WHERE user_id = p_user_id
     AND lower(admin_level::text) = 'operator';

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (
    auth.uid(),
    'operator_active_status_updated',
    'admin_account',
    p_user_id,
    jsonb_build_object('old_active', v_old_active, 'new_active', p_active)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_owner_set_operator_active(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_owner_set_operator_active(uuid, boolean) TO authenticated;

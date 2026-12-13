CREATE OR REPLACE FUNCTION public.owner_list_operator_accounts()
RETURNS TABLE(user_id uuid, admin_level text, active boolean, permission_set jsonb)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN RAISE EXCEPTION 'Only Owner can list admin accounts'; END IF;
  RETURN QUERY SELECT aa.user_id,aa.admin_level,aa.active,aa.permission_set FROM public.admin_accounts aa ORDER BY aa.admin_level,aa.created_at;
END; $$;
CREATE OR REPLACE FUNCTION public.owner_upsert_operator(p_operator_id uuid,p_permissions jsonb,p_active boolean DEFAULT true)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_old jsonb; v_allowed constant text[] := ARRAY['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints','advertisements','fare_management','reports']; v_item text;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN RAISE EXCEPTION 'Only Owner can manage Operator accounts'; END IF;
  IF p_operator_id IS NULL OR NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id=p_operator_id) THEN RAISE EXCEPTION 'Valid existing user account required'; END IF;
  IF jsonb_typeof(p_permissions) <> 'array' THEN RAISE EXCEPTION 'Permissions must be a JSON array'; END IF;
  FOR v_item IN SELECT jsonb_array_elements_text(p_permissions) LOOP IF NOT (v_item = ANY(v_allowed)) THEN RAISE EXCEPTION 'Unknown permission: %',v_item; END IF; END LOOP;
  SELECT permission_set INTO v_old FROM public.admin_accounts WHERE user_id=p_operator_id AND admin_level='operator' FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.admin_accounts WHERE user_id=p_operator_id AND admin_level='owner') THEN RAISE EXCEPTION 'Owner account cannot be changed as Operator'; END IF;
  INSERT INTO public.admin_accounts(user_id,admin_level,active,created_by,permission_set) VALUES(p_operator_id,'operator',coalesce(p_active,true),auth.uid(),p_permissions)
  ON CONFLICT(user_id) DO UPDATE SET admin_level='operator',active=EXCLUDED.active,permission_set=EXCLUDED.permission_set;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'operator_permissions_updated','admin_account',p_operator_id,jsonb_build_object('old_permissions',coalesce(v_old,'[]'::jsonb),'new_permissions',p_permissions,'active',coalesce(p_active,true)));
  RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.owner_list_operator_accounts() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.owner_upsert_operator(uuid,jsonb,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_list_operator_accounts() TO authenticated;
GRANT EXECUTE ON FUNCTION public.owner_upsert_operator(uuid,jsonb,boolean) TO authenticated;

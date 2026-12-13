-- v326: Remove retired security-deposit permission from operators and partner review.
UPDATE public.admin_accounts SET permission_set=coalesce((SELECT jsonb_agg(value) FROM jsonb_array_elements_text(coalesce(permission_set,'[]'::jsonb)) AS x(value) WHERE value<>'security_deposit_manage'),'[]'::jsonb) WHERE permission_set @> '"security_deposit_manage"'::jsonb;
CREATE OR REPLACE FUNCTION public.admin_list_pending_vehicle_owners()
RETURNS TABLE(user_id uuid,full_name text,phone text,verification_status text,review_note text,created_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 RETURN QUERY SELECT v.user_id,v.full_name,v.phone,v.verification_status,v.review_note,v.created_at FROM public.vehicle_owner_profiles v WHERE v.verification_status='pending' ORDER BY v.created_at;
END; $$;
CREATE OR REPLACE FUNCTION public.admin_owner_upsert_operator(p_user_id uuid,p_permission_set jsonb,p_active boolean DEFAULT true)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE allowed text[]:=ARRAY['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints','advertisements','fare_management','service_area_management','tourism_management','tour_operator_verification','reports','finance','payment_reports']; requested text[];
BEGIN
 IF NOT public.admin_owner_required() THEN RAISE EXCEPTION 'Owner permission required'; END IF;
 IF p_user_id IS NULL OR p_user_id=auth.uid() THEN RAISE EXCEPTION 'A different registered user ID is required'; END IF;
 IF jsonb_typeof(coalesce(p_permission_set,'[]'::jsonb))<>'array' THEN RAISE EXCEPTION 'permission_set must be a JSON array'; END IF;
 SELECT coalesce(array_agg(value),ARRAY[]::text[]) INTO requested FROM jsonb_array_elements_text(coalesce(p_permission_set,'[]'::jsonb)) AS t(value);
 IF EXISTS(SELECT 1 FROM unnest(requested) p WHERE NOT(p=ANY(allowed))) THEN RAISE EXCEPTION 'Unknown operator permission'; END IF;
 IF EXISTS(SELECT 1 FROM public.admin_accounts a WHERE a.user_id=p_user_id AND lower(a.admin_level::text)='owner') THEN RAISE EXCEPTION 'Owner account cannot be changed as an Operator'; END IF;
 INSERT INTO public.admin_accounts(user_id,admin_level,active,permission_set) VALUES(p_user_id,'Operator',coalesce(p_active,true),to_jsonb(requested)) ON CONFLICT(user_id) DO UPDATE SET admin_level='Operator',active=excluded.active,permission_set=excluded.permission_set;
END; $$;
CREATE OR REPLACE FUNCTION public.owner_upsert_operator(p_operator_id uuid,p_permissions jsonb,p_active boolean DEFAULT true)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_old jsonb; v_allowed constant text[]:=ARRAY['driver_verification','hotel_verification','hotel_media_review','hotel_support','booking_management','complaints','advertisements','fare_management','service_area_management','tourism_management','tour_operator_verification','reports','finance','payment_reports']; v_item text;
BEGIN
 IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN RAISE EXCEPTION 'Only Owner can manage Operator accounts'; END IF;
 IF p_operator_id IS NULL OR NOT EXISTS(SELECT 1 FROM auth.users WHERE id=p_operator_id) THEN RAISE EXCEPTION 'Valid existing user account required'; END IF;
 IF jsonb_typeof(p_permissions)<>'array' THEN RAISE EXCEPTION 'Permissions must be a JSON array'; END IF;
 FOR v_item IN SELECT jsonb_array_elements_text(p_permissions) LOOP IF NOT(v_item=ANY(v_allowed)) THEN RAISE EXCEPTION 'Unknown permission: %',v_item; END IF; END LOOP;
 IF EXISTS(SELECT 1 FROM public.admin_accounts WHERE user_id=p_operator_id AND admin_level='owner') THEN RAISE EXCEPTION 'Owner account cannot be changed as Operator'; END IF;
 SELECT permission_set INTO v_old FROM public.admin_accounts WHERE user_id=p_operator_id AND admin_level='operator' FOR UPDATE;
 INSERT INTO public.admin_accounts(user_id,admin_level,active,created_by,permission_set) VALUES(p_operator_id,'operator',coalesce(p_active,true),auth.uid(),p_permissions) ON CONFLICT(user_id) DO UPDATE SET admin_level='operator',active=excluded.active,permission_set=excluded.permission_set;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'operator_permissions_updated','admin_account',p_operator_id,jsonb_build_object('old_permissions',coalesce(v_old,'[]'::jsonb),'new_permissions',p_permissions,'active',coalesce(p_active,true)));
 RETURN true;
END; $$;

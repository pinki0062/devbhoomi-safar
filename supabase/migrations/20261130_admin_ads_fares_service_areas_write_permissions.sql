-- Applied to the live Devbhoomi Safar Supabase project.
-- Operator permission catalogue additions and Admin write RPCs.

CREATE OR REPLACE FUNCTION public.owner_set_operator_permissions(
  p_operator_id uuid, p_permissions jsonb
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_old jsonb;
  v_allowed constant text[] := ARRAY[
    'driver_verification','hotel_verification','hotel_media_review',
    'hotel_support','booking_management','complaints','advertisements',
    'fare_management','service_area_management','reports'
  ];
  v_item text;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only Owner can manage Operator permissions';
  END IF;
  IF jsonb_typeof(p_permissions) <> 'array' THEN
    RAISE EXCEPTION 'Permissions must be a JSON array';
  END IF;
  FOR v_item IN SELECT jsonb_array_elements_text(p_permissions) LOOP
    IF NOT (v_item = ANY(v_allowed)) THEN RAISE EXCEPTION 'Unknown permission: %',v_item; END IF;
  END LOOP;
  SELECT permission_set INTO v_old FROM public.admin_accounts
  WHERE user_id=p_operator_id AND admin_level='operator' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Operator account not found'; END IF;
  UPDATE public.admin_accounts SET permission_set=p_permissions
  WHERE user_id=p_operator_id AND admin_level='operator';
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'operator_permissions_updated','admin_account',p_operator_id,
    jsonb_build_object('old_permissions',v_old,'new_permissions',p_permissions));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.owner_upsert_operator(
  p_operator_id uuid, p_permissions jsonb, p_active boolean DEFAULT true
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_old jsonb;
  v_allowed constant text[] := ARRAY[
    'driver_verification','hotel_verification','hotel_media_review',
    'hotel_support','booking_management','complaints','advertisements',
    'fare_management','service_area_management','reports'
  ];
  v_item text;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Only Owner can manage Operator accounts';
  END IF;
  IF p_operator_id IS NULL OR NOT EXISTS(SELECT 1 FROM auth.users WHERE id=p_operator_id) THEN
    RAISE EXCEPTION 'Valid existing user account required';
  END IF;
  IF jsonb_typeof(p_permissions) <> 'array' THEN
    RAISE EXCEPTION 'Permissions must be a JSON array';
  END IF;
  FOR v_item IN SELECT jsonb_array_elements_text(p_permissions) LOOP
    IF NOT (v_item = ANY(v_allowed)) THEN RAISE EXCEPTION 'Unknown permission: %',v_item; END IF;
  END LOOP;
  IF EXISTS(SELECT 1 FROM public.admin_accounts WHERE user_id=p_operator_id AND admin_level='owner') THEN
    RAISE EXCEPTION 'Owner account cannot be changed as Operator';
  END IF;
  SELECT permission_set INTO v_old FROM public.admin_accounts
  WHERE user_id=p_operator_id AND admin_level='operator' FOR UPDATE;
  INSERT INTO public.admin_accounts(user_id,admin_level,active,created_by,permission_set)
  VALUES(p_operator_id,'operator',coalesce(p_active,true),auth.uid(),p_permissions)
  ON CONFLICT(user_id) DO UPDATE SET
    admin_level='operator',active=EXCLUDED.active,permission_set=EXCLUDED.permission_set;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'operator_permissions_updated','admin_account',p_operator_id,
    jsonb_build_object('old_permissions',coalesce(v_old,'[]'::jsonb),'new_permissions',p_permissions,'active',coalesce(p_active,true)));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_save_ad(
  p_ad_id uuid, p_advertiser_type text, p_title text, p_image_path text,
  p_message text, p_start_at timestamptz, p_end_at timestamptz
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required';
  END IF;
  IF nullif(trim(p_advertiser_type),'') IS NULL OR nullif(trim(p_title),'') IS NULL THEN
    RAISE EXCEPTION 'Advertiser type and title are required';
  END IF;
  IF p_start_at IS NOT NULL AND p_end_at IS NOT NULL AND p_end_at <= p_start_at THEN
    RAISE EXCEPTION 'Advertisement end must be after start';
  END IF;
  IF p_ad_id IS NULL THEN
    INSERT INTO public.ads(advertiser_type,title,image_path,message,start_at,end_at,active,approval_status)
    VALUES(trim(p_advertiser_type),trim(p_title),p_image_path,nullif(trim(coalesce(p_message,'')),''),
      p_start_at,p_end_at,false,'pending') RETURNING id INTO v_id;
  ELSE
    UPDATE public.ads SET advertiser_type=trim(p_advertiser_type),title=trim(p_title),
      image_path=p_image_path,message=nullif(trim(coalesce(p_message,'')),''),
      start_at=p_start_at,end_at=p_end_at,active=false,approval_status='pending'
    WHERE id=p_ad_id RETURNING id INTO v_id;
    IF v_id IS NULL THEN RAISE EXCEPTION 'Advertisement not found'; END IF;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'ad_saved','advertisement',v_id,jsonb_build_object('approval_status','pending'));
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_ad_status(
  p_ad_id uuid,p_status text,p_active boolean
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_old text;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('advertisements') THEN
    RAISE EXCEPTION 'Advertisement permission required';
  END IF;
  IF p_status NOT IN ('approved','rejected') THEN RAISE EXCEPTION 'Invalid ad status'; END IF;
  SELECT approval_status INTO v_old FROM public.ads WHERE id=p_ad_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Advertisement not found'; END IF;
  UPDATE public.ads SET approval_status=p_status,
    active=(p_status='approved' AND coalesce(p_active,false)
      AND (start_at IS NULL OR start_at <= now())
      AND (end_at IS NULL OR end_at > now()))
  WHERE id=p_ad_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'ad_status_updated','advertisement',p_ad_id,
    jsonb_build_object('old_status',v_old,'new_status',p_status,'active',p_active));
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
  p_rule_id uuid,p_area_type text,p_vehicle_category text,
  p_base_fare numeric,p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,
  p_active_from timestamptz,p_active boolean
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
    RAISE EXCEPTION 'Fare management permission required';
  END IF;
  IF p_area_type NOT IN ('hilly','plain') OR nullif(trim(p_vehicle_category),'') IS NULL
     OR p_base_fare < 0 OR p_per_km < 0 OR p_waiting_rate < 0 OR p_night_rate < 0 THEN
    RAISE EXCEPTION 'Invalid fare rule values';
  END IF;
  IF p_active THEN
    UPDATE public.fare_rules SET active=false
    WHERE area_type=p_area_type AND vehicle_category=trim(p_vehicle_category)
      AND active=true AND (p_rule_id IS NULL OR id<>p_rule_id);
  END IF;
  IF p_rule_id IS NULL THEN
    INSERT INTO public.fare_rules(area_type,vehicle_category,base_fare,per_km,waiting_rate,night_rate,active_from,active)
    VALUES(p_area_type,trim(p_vehicle_category),p_base_fare,p_per_km,p_waiting_rate,p_night_rate,
      coalesce(p_active_from,now()),coalesce(p_active,true)) RETURNING id INTO v_id;
  ELSE
    UPDATE public.fare_rules SET area_type=p_area_type,vehicle_category=trim(p_vehicle_category),
      base_fare=p_base_fare,per_km=p_per_km,waiting_rate=p_waiting_rate,night_rate=p_night_rate,
      active_from=coalesce(p_active_from,now()),active=coalesce(p_active,false)
    WHERE id=p_rule_id RETURNING id INTO v_id;
    IF v_id IS NULL THEN RAISE EXCEPTION 'Fare rule not found'; END IF;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'fare_rule_saved','fare_rule',v_id,
    jsonb_build_object('area_type',p_area_type,'vehicle_category',p_vehicle_category,'active',p_active));
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_save_service_area(
  p_area_id uuid,p_district text,p_locality text,
  p_local_auto_enabled boolean,p_active boolean
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('service_area_management') THEN
    RAISE EXCEPTION 'Service area management permission required';
  END IF;
  IF nullif(trim(p_district),'') IS NULL OR nullif(trim(p_locality),'') IS NULL THEN
    RAISE EXCEPTION 'District and locality are required';
  END IF;
  IF p_area_id IS NULL THEN
    INSERT INTO public.service_areas(district,locality,local_auto_enabled,active)
    VALUES(trim(p_district),trim(p_locality),coalesce(p_local_auto_enabled,false),coalesce(p_active,true))
    ON CONFLICT(district,locality) DO UPDATE SET
      local_auto_enabled=EXCLUDED.local_auto_enabled,active=EXCLUDED.active
    RETURNING id INTO v_id;
  ELSE
    UPDATE public.service_areas SET district=trim(p_district),locality=trim(p_locality),
      local_auto_enabled=coalesce(p_local_auto_enabled,false),active=coalesce(p_active,true)
    WHERE id=p_area_id RETURNING id INTO v_id;
    IF v_id IS NULL THEN RAISE EXCEPTION 'Service area not found'; END IF;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'service_area_saved','service_area',v_id,
    jsonb_build_object('district',p_district,'locality',p_locality,
      'local_auto_enabled',p_local_auto_enabled,'active',p_active));
  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_set_ad_status(uuid,text,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,timestamptz,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_save_service_area(uuid,text,text,boolean,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_ad(uuid,text,text,text,text,timestamptz,timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_ad_status(uuid,text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,timestamptz,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_save_service_area(uuid,text,text,boolean,boolean) TO authenticated;

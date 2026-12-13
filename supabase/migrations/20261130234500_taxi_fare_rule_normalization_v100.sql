CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
 p_rule_id uuid,p_area_type text,p_vehicle_category text,
 p_base_fare numeric,p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,
 p_active_from timestamptz,p_active boolean
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
   RAISE EXCEPTION 'Fare management permission required';
 END IF;
 IF p_area_type NOT IN ('hilly','plain') OR nullif(trim(p_vehicle_category),'') IS NULL
    OR p_base_fare IS NULL OR p_per_km IS NULL OR p_waiting_rate IS NULL OR p_night_rate IS NULL
    OR p_base_fare < 0 OR p_per_km < 0 OR p_waiting_rate < 0 OR p_night_rate < 0
    OR p_base_fare = 'NaN'::numeric OR p_per_km = 'NaN'::numeric
    OR p_waiting_rate = 'NaN'::numeric OR p_night_rate = 'NaN'::numeric THEN
   RAISE EXCEPTION 'Invalid fare rule values';
 END IF;
 IF p_active THEN
   UPDATE public.fare_rules SET active=false
   WHERE area_type=p_area_type
     AND lower(trim(vehicle_category))=lower(trim(p_vehicle_category))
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
   jsonb_build_object('area_type',p_area_type,'vehicle_category',trim(p_vehicle_category),'active',p_active));
 RETURN v_id;
END;
$$;

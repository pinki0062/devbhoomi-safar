-- Keep the Admin Fare editor aligned with the RTO fare keys created in v305
-- and consumed by the approved-vehicle RTO mapping in v309.
-- This changes only the Admin fare-rule validation allowlist.
CREATE OR REPLACE FUNCTION public.admin_save_fare_rule_v2(
 p_rule_id uuid,
 p_area_type text,
 p_vehicle_category text,
 p_base_fare numeric,
 p_minimum_fare numeric,
 p_per_km numeric,
 p_waiting_rate numeric,
 p_night_rate numeric,
 p_night_surcharge_percent numeric,
 p_included_km numeric,
 p_included_fare numeric,
 p_active_from timestamptz,
 p_active boolean
) RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE
 v_id uuid;
 v_category text:=lower(trim(coalesce(p_vehicle_category,'')));
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
  RAISE EXCEPTION 'Fare management permission required';
 END IF;

 IF p_area_type NOT IN ('hilly','plain')
  OR v_category NOT IN (
   'scooter','bike','car','auto','taxi',
   'sadharan_non_ac','sadharan_ac',
   'deluxe_non_ac','deluxe_ac',
   'luxury_non_ac','super_luxury_non_ac'
  )
  OR p_base_fare IS NULL OR p_minimum_fare IS NULL OR p_per_km IS NULL
  OR p_waiting_rate IS NULL OR p_night_rate IS NULL
  OR p_night_surcharge_percent IS NULL OR p_included_km IS NULL OR p_included_fare IS NULL
  OR p_base_fare<0 OR p_minimum_fare<0 OR p_per_km<0
  OR p_waiting_rate<0 OR p_night_rate<0
  OR p_night_surcharge_percent<0 OR p_night_surcharge_percent>300
  OR p_included_km<0 OR p_included_fare<0
  OR p_base_fare='NaN'::numeric OR p_minimum_fare='NaN'::numeric
  OR p_per_km='NaN'::numeric OR p_waiting_rate='NaN'::numeric
  OR p_night_rate='NaN'::numeric OR p_night_surcharge_percent='NaN'::numeric
  OR p_included_km='NaN'::numeric OR p_included_fare='NaN'::numeric
 THEN
  RAISE EXCEPTION 'Invalid fare rule values or vehicle category';
 END IF;

 IF v_category='auto' AND (p_included_km<=0 OR p_included_fare<=0) THEN
  RAISE EXCEPTION 'Auto fare requires an included distance and its fare amount';
 END IF;
 IF v_category<>'auto' AND (p_included_km<>0 OR p_included_fare<>0) THEN
  RAISE EXCEPTION 'Included distance/fare is currently reserved for Auto fare slabs';
 END IF;

 IF coalesce(p_active,true) THEN
  UPDATE public.fare_rules
  SET active=false
  WHERE area_type=p_area_type
    AND lower(trim(vehicle_category))=v_category
    AND active=true
    AND (p_rule_id IS NULL OR id<>p_rule_id);
 END IF;

 IF p_rule_id IS NULL THEN
  INSERT INTO public.fare_rules(
   area_type,vehicle_category,base_fare,minimum_fare,per_km,waiting_rate,
   night_rate,night_surcharge_percent,included_km,included_fare,active_from,active
  )
  VALUES(
   p_area_type,trim(p_vehicle_category),p_base_fare,p_minimum_fare,p_per_km,
   p_waiting_rate,p_night_rate,p_night_surcharge_percent,p_included_km,p_included_fare,
   coalesce(p_active_from,now()),coalesce(p_active,true)
  )
  RETURNING id INTO v_id;
 ELSE
  UPDATE public.fare_rules
  SET area_type=p_area_type,
      vehicle_category=trim(p_vehicle_category),
      base_fare=p_base_fare,
      minimum_fare=p_minimum_fare,
      per_km=p_per_km,
      waiting_rate=p_waiting_rate,
      night_rate=p_night_rate,
      night_surcharge_percent=p_night_surcharge_percent,
      included_km=p_included_km,
      included_fare=p_included_fare,
      active_from=coalesce(p_active_from,now()),
      active=coalesce(p_active,false)
  WHERE id=p_rule_id
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN RAISE EXCEPTION 'Fare rule not found'; END IF;
 END IF;

 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(
  auth.uid(),'fare_rule_saved_v3','fare_rule',v_id,
  jsonb_build_object(
   'area_type',p_area_type,'vehicle_category',v_category,
   'base_fare',p_base_fare,'minimum_fare',p_minimum_fare,'per_km',p_per_km,
   'waiting_rate',p_waiting_rate,'night_rate',p_night_rate,
   'night_surcharge_percent',p_night_surcharge_percent,
   'included_km',p_included_km,'included_fare',p_included_fare,'active',p_active
  )
 );
 RETURN v_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_save_fare_rule_v2(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule_v2(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean) TO authenticated;

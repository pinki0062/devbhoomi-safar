-- v108: Minimum Fare support; see ADMIN_MINIMUM_FARE_V108_HI.md for behavior.
ALTER TABLE public.fare_rules
  ADD COLUMN IF NOT EXISTS minimum_fare numeric NOT NULL DEFAULT 0;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.fare_rules'::regclass
      AND conname='fare_rules_minimum_fare_nonnegative'
  ) THEN
    ALTER TABLE public.fare_rules
      ADD CONSTRAINT fare_rules_minimum_fare_nonnegative
      CHECK (minimum_fare >= 0 AND minimum_fare <> 'NaN'::numeric);
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
 p_rule_id uuid, p_area_type text, p_vehicle_category text,
 p_base_fare numeric, p_minimum_fare numeric, p_per_km numeric,
 p_waiting_rate numeric, p_night_rate numeric,
 p_active_from timestamptz, p_active boolean
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
   RAISE EXCEPTION 'Fare management permission required';
 END IF;
 IF p_area_type NOT IN ('hilly','plain')
    OR nullif(trim(p_vehicle_category),'') IS NULL
    OR p_base_fare IS NULL OR p_minimum_fare IS NULL OR p_per_km IS NULL
    OR p_waiting_rate IS NULL OR p_night_rate IS NULL
    OR p_base_fare < 0 OR p_minimum_fare < 0 OR p_per_km < 0
    OR p_waiting_rate < 0 OR p_night_rate < 0
    OR p_base_fare = 'NaN'::numeric OR p_minimum_fare = 'NaN'::numeric
    OR p_per_km = 'NaN'::numeric OR p_waiting_rate = 'NaN'::numeric
    OR p_night_rate = 'NaN'::numeric THEN
   RAISE EXCEPTION 'Invalid fare rule values';
 END IF;
 IF p_active THEN
   UPDATE public.fare_rules SET active=false
   WHERE area_type=p_area_type
     AND lower(trim(vehicle_category))=lower(trim(p_vehicle_category))
     AND active=true AND (p_rule_id IS NULL OR id<>p_rule_id);
 END IF;
 IF p_rule_id IS NULL THEN
   INSERT INTO public.fare_rules(area_type,vehicle_category,base_fare,minimum_fare,per_km,waiting_rate,night_rate,active_from,active)
   VALUES(p_area_type,trim(p_vehicle_category),p_base_fare,p_minimum_fare,p_per_km,p_waiting_rate,p_night_rate,
     coalesce(p_active_from,now()),coalesce(p_active,true)) RETURNING id INTO v_id;
 ELSE
   UPDATE public.fare_rules SET area_type=p_area_type,vehicle_category=trim(p_vehicle_category),
     base_fare=p_base_fare,minimum_fare=p_minimum_fare,per_km=p_per_km,
     waiting_rate=p_waiting_rate,night_rate=p_night_rate,
     active_from=coalesce(p_active_from,now()),active=coalesce(p_active,false)
   WHERE id=p_rule_id RETURNING id INTO v_id;
   IF v_id IS NULL THEN RAISE EXCEPTION 'Fare rule not found'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'fare_rule_saved','fare_rule',v_id,
   jsonb_build_object('area_type',p_area_type,'vehicle_category',trim(p_vehicle_category),
     'base_fare',p_base_fare,'minimum_fare',p_minimum_fare,'per_km',p_per_km,
     'waiting_rate',p_waiting_rate,'night_rate',p_night_rate,'active',p_active));
 RETURN v_id;
END;
$function$;

-- Backward-compatible signature for earlier app versions.
CREATE OR REPLACE FUNCTION public.admin_save_fare_rule(
 p_rule_id uuid, p_area_type text, p_vehicle_category text,
 p_base_fare numeric, p_per_km numeric, p_waiting_rate numeric,
 p_night_rate numeric, p_active_from timestamptz, p_active boolean
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $function$
BEGIN
 RETURN public.admin_save_fare_rule(
   p_rule_id,p_area_type,p_vehicle_category,p_base_fare,0,
   p_per_km,p_waiting_rate,p_night_rate,p_active_from,p_active
 );
END;
$function$;

REVOKE ALL ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,timestamptz,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule(uuid,text,text,numeric,numeric,numeric,numeric,timestamptz,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.quote_taxi_fare(
 p_vehicle_category text, p_area_type text, p_distance_km numeric,
 p_waiting_minutes integer DEFAULT 0, p_scheduled_at timestamptz DEFAULT now(),
 p_toll numeric DEFAULT 0, p_parking numeric DEFAULT 0, p_permit numeric DEFAULT 0
)
RETURNS jsonb LANGUAGE plpgsql STABLE
SET search_path TO 'public','pg_temp'
AS $function$
DECLARE
 v_rule public.fare_rules%ROWTYPE;
 v_night boolean;
 v_waiting numeric;
 v_night_charge numeric;
 v_subtotal numeric;
 v_minimum_adjustment numeric;
 v_total numeric;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF nullif(trim(p_vehicle_category),'') IS NULL OR p_area_type NOT IN ('hilly','plain') THEN
   RAISE EXCEPTION 'Valid vehicle category and area type are required';
 END IF;
 IF p_distance_km IS NULL OR p_distance_km < 0 OR p_distance_km > 2000
    OR coalesce(p_waiting_minutes,0) < 0 OR coalesce(p_waiting_minutes,0) > 1440
    OR coalesce(p_toll,0) < 0 OR coalesce(p_parking,0) < 0 OR coalesce(p_permit,0) < 0 THEN
   RAISE EXCEPTION 'Invalid distance, waiting time or extra charges';
 END IF;
 SELECT * INTO v_rule FROM public.fare_rules
  WHERE active=true AND area_type=p_area_type
    AND lower(vehicle_category)=lower(trim(p_vehicle_category))
    AND active_from<=coalesce(p_scheduled_at,now())
  ORDER BY active_from DESC,created_at DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'No active fare rule for this vehicle and area'; END IF;
 v_night := extract(hour from (coalesce(p_scheduled_at,now()) AT TIME ZONE 'Asia/Kolkata')) >= 22
         OR extract(hour from (coalesce(p_scheduled_at,now()) AT TIME ZONE 'Asia/Kolkata')) < 6;
 v_waiting := coalesce(p_waiting_minutes,0)*v_rule.waiting_rate;
 v_night_charge := CASE WHEN v_night THEN v_rule.night_rate ELSE 0 END;
 v_subtotal := v_rule.base_fare+(p_distance_km*v_rule.per_km)+v_waiting+v_night_charge;
 v_minimum_adjustment := greatest(0,v_rule.minimum_fare-v_subtotal);
 v_total := v_subtotal+v_minimum_adjustment+coalesce(p_toll,0)+coalesce(p_parking,0)+coalesce(p_permit,0);
 RETURN jsonb_build_object(
   'currency','INR','vehicle_category',v_rule.vehicle_category,'area_type',v_rule.area_type,
   'distance_km',p_distance_km,'base_fare',v_rule.base_fare,
   'minimum_fare',v_rule.minimum_fare,'minimum_fare_adjustment',round(v_minimum_adjustment,2),
   'per_km_rate',v_rule.per_km,'distance_charge',round(p_distance_km*v_rule.per_km,2),
   'waiting_minutes',coalesce(p_waiting_minutes,0),'waiting_charge',round(v_waiting,2),
   'night_charge',v_night_charge,'night_applied',v_night,
   'toll',coalesce(p_toll,0),'parking',coalesce(p_parking,0),'permit',coalesce(p_permit,0),
   'total_fare',round(v_total,2),'fare_rule_id',v_rule.id,'fare_rule_active_from',v_rule.active_from
 );
END;
$function$;

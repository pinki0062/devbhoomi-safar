-- Server-side taxi fare estimate from Admin-managed active fare rules.
-- Does not write bookings or snapshot a fare until the booking flow supplies trusted route distance.
CREATE OR REPLACE FUNCTION public.quote_taxi_fare(
  p_vehicle_category text,
  p_area_type text,
  p_distance_km numeric,
  p_waiting_minutes integer DEFAULT 0,
  p_scheduled_at timestamptz DEFAULT now(),
  p_toll numeric DEFAULT 0,
  p_parking numeric DEFAULT 0,
  p_permit numeric DEFAULT 0
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER
SET search_path = public, pg_temp AS $function$
DECLARE
  v_rule public.fare_rules%ROWTYPE;
  v_night boolean;
  v_waiting numeric;
  v_night_charge numeric;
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
   WHERE active = true AND area_type = p_area_type
     AND lower(vehicle_category) = lower(trim(p_vehicle_category))
     AND active_from <= coalesce(p_scheduled_at, now())
   ORDER BY active_from DESC, created_at DESC LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'No active fare rule for this vehicle and area'; END IF;
  v_night := extract(hour from (coalesce(p_scheduled_at,now()) AT TIME ZONE 'Asia/Kolkata')) >= 22
          OR extract(hour from (coalesce(p_scheduled_at,now()) AT TIME ZONE 'Asia/Kolkata')) < 6;
  v_waiting := coalesce(p_waiting_minutes,0) * v_rule.waiting_rate;
  v_night_charge := CASE WHEN v_night THEN v_rule.night_rate ELSE 0 END;
  v_total := v_rule.base_fare + (p_distance_km * v_rule.per_km) + v_waiting + v_night_charge
           + coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);
  RETURN jsonb_build_object(
    'currency','INR','vehicle_category',v_rule.vehicle_category,'area_type',v_rule.area_type,
    'distance_km',p_distance_km,'base_fare',v_rule.base_fare,'per_km_rate',v_rule.per_km,
    'distance_charge',round(p_distance_km * v_rule.per_km,2),
    'waiting_minutes',coalesce(p_waiting_minutes,0),'waiting_charge',round(v_waiting,2),
    'night_charge',v_night_charge,'night_applied',v_night,
    'toll',coalesce(p_toll,0),'parking',coalesce(p_parking,0),'permit',coalesce(p_permit,0),
    'total_fare',round(v_total,2),'fare_rule_id',v_rule.id,'fare_rule_active_from',v_rule.active_from
  );
END;
$function$;
REVOKE ALL ON FUNCTION public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric) TO authenticated;

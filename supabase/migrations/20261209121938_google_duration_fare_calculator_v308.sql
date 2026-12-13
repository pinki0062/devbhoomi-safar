-- v308: Google route-duration aware fare quote. Per-km remains the only Admin-entered rate;
-- platform calculation components are explicit defaults until a tax/surge policy is approved.
-- Remove the older overload so calls cannot resolve ambiguously.
DROP FUNCTION IF EXISTS public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric);
DROP FUNCTION IF EXISTS public.quote_taxi_fare_for_pickup(text,text,text,numeric,integer,timestamptz,numeric,numeric,numeric);
CREATE OR REPLACE FUNCTION public.quote_taxi_fare(
  p_vehicle_category text,
  p_area_type text,
  p_distance_km numeric,
  p_waiting_minutes integer DEFAULT 0,
  p_scheduled_at timestamptz DEFAULT now(),
  p_toll numeric DEFAULT 0,
  p_parking numeric DEFAULT 0,
  p_permit numeric DEFAULT 0,
  p_trip_minutes numeric DEFAULT 0
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER
SET search_path = public, pg_temp AS $function$
DECLARE
  v_rule public.fare_rules%ROWTYPE;
  v_night boolean;
  v_waiting numeric;
  v_night_charge numeric;
  v_total numeric;
  v_time_charge numeric;
  v_surge_multiplier numeric := 1;
  v_gst_percent numeric := 0;
  v_subtotal numeric;
  v_gst numeric;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF nullif(trim(p_vehicle_category),'') IS NULL OR p_area_type NOT IN ('hilly','plain') THEN
    RAISE EXCEPTION 'Valid vehicle category and area type are required';
  END IF;
  IF p_distance_km IS NULL OR p_distance_km < 0 OR p_distance_km > 2000
     OR coalesce(p_waiting_minutes,0) < 0 OR coalesce(p_waiting_minutes,0) > 1440
     OR coalesce(p_toll,0) < 0 OR coalesce(p_parking,0) < 0 OR coalesce(p_permit,0) < 0
     OR coalesce(p_trip_minutes,0) < 0 OR coalesce(p_trip_minutes,0) > 2880 THEN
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
  -- Platform defaults: no extra time/surge/GST component until Admin configures an applicable policy.
  v_time_charge := 0;
  v_subtotal := (v_rule.base_fare + (p_distance_km * v_rule.per_km) + v_time_charge) * v_surge_multiplier;
  v_gst := round(v_subtotal * v_gst_percent / 100, 2);
  v_total := greatest(v_rule.minimum_fare, v_subtotal + v_gst) + v_waiting + v_night_charge
           + coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);
  RETURN jsonb_build_object(
    'currency','INR','vehicle_category',v_rule.vehicle_category,'area_type',v_rule.area_type,
    'distance_km',p_distance_km,'base_fare',v_rule.base_fare,'per_km_rate',v_rule.per_km,
    'distance_charge',round(p_distance_km * v_rule.per_km,2),
    'trip_minutes',coalesce(p_trip_minutes,0),'time_charge',v_time_charge,
    'surge_multiplier',v_surge_multiplier,'gst_percent',v_gst_percent,'gst_amount',v_gst,
    'waiting_minutes',coalesce(p_waiting_minutes,0),'waiting_charge',round(v_waiting,2),
    'night_charge',v_night_charge,'night_applied',v_night,
    'toll',coalesce(p_toll,0),'parking',coalesce(p_parking,0),'permit',coalesce(p_permit,0),
    'subtotal',round(v_subtotal,2),'total_fare',round(v_total,2),'fare_rule_id',v_rule.id,'fare_rule_active_from',v_rule.active_from
  );
END;
$function$;
REVOKE ALL ON FUNCTION public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric) TO authenticated;
CREATE OR REPLACE FUNCTION public.quote_taxi_fare_for_pickup(
  p_vehicle_category text,
  p_booking_type text,
  p_pickup text,
  p_distance_km numeric,
  p_waiting_minutes integer DEFAULT 0,
  p_scheduled_at timestamp with time zone DEFAULT now(),
  p_toll numeric DEFAULT 0,
  p_parking numeric DEFAULT 0,
  p_permit numeric DEFAULT 0,
  p_trip_minutes numeric DEFAULT 0
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $$
DECLARE
  v_area public.service_areas%ROWTYPE;
  v_fare jsonb;
  v_category text := lower(trim(coalesce(p_vehicle_category,'')));
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_booking_type NOT IN ('local','outstation_personal')
     OR nullif(trim(p_pickup),'') IS NULL THEN
    RAISE EXCEPTION 'Valid booking type and pickup locality are required';
  END IF;
  IF v_category IN ('auto','bike','scooter') AND p_booking_type <> 'local' THEN
    RAISE EXCEPTION 'Auto, Bike and Scooter are Local-only services';
  END IF;
  SELECT * INTO v_area FROM public.service_areas sa
   WHERE sa.active=true AND lower(p_pickup) LIKE '%' || lower(sa.locality) || '%'
   ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND OR v_area.area_type IS NULL THEN
    RAISE EXCEPTION 'Pickup locality is not configured with Hilly/Plain fare area by Admin';
  END IF;
  IF v_category='auto' AND (v_area.area_type <> 'plain' OR NOT v_area.local_auto_enabled) THEN
    RAISE EXCEPTION 'Auto is available only for enabled Plain-area Local service';
  END IF;
  v_fare := public.quote_taxi_fare(
    p_vehicle_category,v_area.area_type,p_distance_km,
    coalesce(p_waiting_minutes,0),coalesce(p_scheduled_at,now()),
    coalesce(p_toll,0),coalesce(p_parking,0),coalesce(p_permit,0),coalesce(p_trip_minutes,0)
  );
  RETURN v_fare || jsonb_build_object(
    'pickup_locality',v_area.locality,'district',v_area.district,
    'local_auto_enabled',v_area.local_auto_enabled,'booking_type',p_booking_type
  );
END;
$$;
REVOKE ALL ON FUNCTION public.quote_taxi_fare_for_pickup(text,text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.quote_taxi_fare_for_pickup(text,text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric) TO authenticated;

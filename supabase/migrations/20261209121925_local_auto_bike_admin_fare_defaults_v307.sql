-- v307: Admin-managed Local Auto and Bike/Scooter starter rates.
-- Auto is plain-area Local only. Bike/Scooter are Local only; hill rate is plain + Rs 2/km.
-- Existing Admin Fare Management RPC remains the only supported edit path.
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT * FROM (VALUES
    ('plain','auto',15::numeric),
    ('plain','bike',8::numeric),
    ('hilly','bike',10::numeric),
    ('plain','scooter',8::numeric),
    ('hilly','scooter',10::numeric)
  ) AS v(area_type,vehicle_category,per_km)
  LOOP
    IF EXISTS (
      SELECT 1 FROM public.fare_rules f
      WHERE f.area_type=r.area_type
        AND lower(trim(f.vehicle_category))=r.vehicle_category
    ) THEN
      UPDATE public.fare_rules
      SET base_fare=0, minimum_fare=0, per_km=r.per_km,
          waiting_rate=0, night_rate=0, active_from=now(), active=true
      WHERE area_type=r.area_type
        AND lower(trim(vehicle_category))=r.vehicle_category;
    ELSE
      INSERT INTO public.fare_rules(
        area_type,vehicle_category,base_fare,minimum_fare,per_km,
        waiting_rate,night_rate,active_from,active
      ) VALUES(r.area_type,r.vehicle_category,0,0,r.per_km,0,0,now(),true);
    END IF;
  END LOOP;
END $$;

-- Enforce Auto as Local + Plain only at the trusted quote endpoint.
CREATE OR REPLACE FUNCTION public.quote_taxi_fare_for_pickup(
  p_vehicle_category text,
  p_booking_type text,
  p_pickup text,
  p_distance_km numeric,
  p_waiting_minutes integer DEFAULT 0,
  p_scheduled_at timestamp with time zone DEFAULT now(),
  p_toll numeric DEFAULT 0,
  p_parking numeric DEFAULT 0,
  p_permit numeric DEFAULT 0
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
    coalesce(p_toll,0),coalesce(p_parking,0),coalesce(p_permit,0)
  );
  RETURN v_fare || jsonb_build_object(
    'pickup_locality',v_area.locality,'district',v_area.district,
    'local_auto_enabled',v_area.local_auto_enabled,'booking_type',p_booking_type
  );
END;
$$;
REVOKE ALL ON FUNCTION public.quote_taxi_fare_for_pickup(text,text,text,numeric,integer,timestamptz,numeric,numeric,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.quote_taxi_fare_for_pickup(text,text,text,numeric,integer,timestamptz,numeric,numeric,numeric) TO authenticated;

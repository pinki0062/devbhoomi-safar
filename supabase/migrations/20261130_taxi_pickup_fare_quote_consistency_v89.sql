-- Resolve pickup terrain and quote fare in one trusted server-side operation.
-- This mirrors create_taxi_booking_with_quote locality and Auto eligibility checks.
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
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Login required';
  END IF;
  IF p_booking_type NOT IN ('local', 'outstation_personal')
     OR nullif(trim(p_pickup), '') IS NULL THEN
    RAISE EXCEPTION 'Valid booking type and pickup locality are required';
  END IF;
  SELECT * INTO v_area
  FROM public.service_areas sa
  WHERE sa.active = true
    AND lower(p_pickup) LIKE '%' || lower(sa.locality) || '%'
  ORDER BY length(sa.locality) DESC
  LIMIT 1;
  IF NOT FOUND OR v_area.area_type IS NULL THEN
    RAISE EXCEPTION 'Pickup locality is not configured with Hilly/Plain fare area by Admin';
  END IF;
  IF lower(coalesce(p_vehicle_category, '')) = 'auto'
     AND (p_booking_type <> 'local' OR NOT v_area.local_auto_enabled) THEN
    RAISE EXCEPTION 'Auto service is not enabled for this pickup area';
  END IF;
  v_fare := public.quote_taxi_fare(
    p_vehicle_category, v_area.area_type, p_distance_km,
    coalesce(p_waiting_minutes, 0), coalesce(p_scheduled_at, now()),
    coalesce(p_toll, 0), coalesce(p_parking, 0), coalesce(p_permit, 0)
  );
  RETURN v_fare || jsonb_build_object(
    'pickup_locality', v_area.locality,
    'district', v_area.district,
    'local_auto_enabled', v_area.local_auto_enabled,
    'booking_type', p_booking_type
  );
END;
$$;
REVOKE ALL ON FUNCTION public.quote_taxi_fare_for_pickup(text, text, text, numeric, integer, timestamptz, numeric, numeric, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.quote_taxi_fare_for_pickup(text, text, text, numeric, integer, timestamptz, numeric, numeric, numeric) TO authenticated;

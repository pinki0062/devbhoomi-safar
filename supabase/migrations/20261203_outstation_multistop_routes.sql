-- Devbhoomi Safar: ordered outstation stops, persisted with server-verified route quote.
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS route_stops jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.bookings
  DROP CONSTRAINT IF EXISTS bookings_route_stops_is_array;
ALTER TABLE public.bookings
  ADD CONSTRAINT bookings_route_stops_is_array
  CHECK (jsonb_typeof(route_stops) = 'array' AND jsonb_array_length(route_stops) <= 2);

-- Keep the existing server-only quote function as the single source of fare rules.
-- This overload wraps it in the same transaction and stores the validated ordered stops.
CREATE OR REPLACE FUNCTION public.create_taxi_booking_with_quote_server_multistop(
  p_customer_id uuid,
  p_booking_type text,
  p_vehicle_category text,
  p_pickup text,
  p_drop_location text,
  p_scheduled_at timestamptz,
  p_distance_km numeric,
  p_distance_source text,
  p_pickup_latitude double precision DEFAULT NULL,
  p_pickup_longitude double precision DEFAULT NULL,
  p_drop_latitude double precision DEFAULT NULL,
  p_drop_longitude double precision DEFAULT NULL,
  p_pickup_place_id text DEFAULT NULL,
  p_drop_place_id text DEFAULT NULL,
  p_stops jsonb DEFAULT '[]'::jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_id uuid;
  v_stops jsonb := coalesce(p_stops, '[]'::jsonb);
  v_stop jsonb;
BEGIN
  IF coalesce(auth.jwt()->>'role','') <> 'service_role' THEN
    RAISE EXCEPTION 'Server-side booking creation only';
  END IF;
  IF jsonb_typeof(v_stops) <> 'array' OR jsonb_array_length(v_stops) > 2 THEN
    RAISE EXCEPTION 'At most 2 ordered route stops are allowed';
  END IF;
  IF p_booking_type <> 'outstation_personal' AND jsonb_array_length(v_stops) > 0 THEN
    RAISE EXCEPTION 'Intermediate stops are only supported for Outstation Personal';
  END IF;
  FOR v_stop IN SELECT value FROM jsonb_array_elements(v_stops)
  LOOP
    IF jsonb_typeof(v_stop) <> 'object'
       OR nullif(trim(v_stop->>'address'), '') IS NULL
       OR length(v_stop->>'address') > 300
       OR length(coalesce(v_stop->>'place_id','')) > 300
       OR ((v_stop->>'latitude' IS NULL) <> (v_stop->>'longitude' IS NULL))
       OR (v_stop->>'latitude' IS NOT NULL AND ((v_stop->>'latitude')::double precision < -90 OR (v_stop->>'latitude')::double precision > 90))
       OR (v_stop->>'longitude' IS NOT NULL AND ((v_stop->>'longitude')::double precision < -180 OR (v_stop->>'longitude')::double precision > 180)) THEN
      RAISE EXCEPTION 'Invalid route stop';
    END IF;
  END LOOP;

  v_id := public.create_taxi_booking_with_quote_server(
    p_customer_id, p_booking_type, p_vehicle_category, p_pickup, p_drop_location,
    p_scheduled_at, p_distance_km, p_distance_source,
    p_pickup_latitude, p_pickup_longitude, p_drop_latitude, p_drop_longitude,
    p_pickup_place_id, p_drop_place_id
  );
  UPDATE public.bookings SET route_stops = v_stops WHERE id = v_id;
  RETURN v_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) TO service_role;

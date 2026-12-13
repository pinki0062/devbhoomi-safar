-- v311: Ensure the persisted Outstation Personal booking uses the same nearest-driver
-- Admin RTO fare as the preview. Accept only server-verified Google or ORS route distance.
CREATE OR REPLACE FUNCTION public.create_taxi_booking_with_quote_server(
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
  p_drop_place_id text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_area public.service_areas%ROWTYPE;
  v_fare jsonb;
  v_id uuid;
  v_category text := lower(trim(coalesce(p_vehicle_category,'')));
BEGIN
  IF coalesce(auth.jwt()->>'role','') <> 'service_role' THEN
    RAISE EXCEPTION 'Server-side booking creation only';
  END IF;
  IF p_customer_id IS NULL OR p_booking_type NOT IN ('local','outstation_personal')
     OR nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL
     OR p_scheduled_at IS NULL THEN
    RAISE EXCEPTION 'Invalid taxi booking details';
  END IF;
  IF p_distance_source NOT IN ('google_maps_server_verified','google_routes_server_verified','openrouteservice_server_verified')
     OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
    RAISE EXCEPTION 'A server-verified route distance is required';
  END IF;
  IF p_scheduled_at < now() - interval '5 minutes' THEN
    RAISE EXCEPTION 'Scheduled time must be current or in the future';
  END IF;
  IF (p_pickup_latitude IS NOT NULL AND (p_pickup_latitude < -90 OR p_pickup_latitude > 90))
     OR (p_drop_latitude IS NOT NULL AND (p_drop_latitude < -90 OR p_drop_latitude > 90))
     OR (p_pickup_longitude IS NOT NULL AND (p_pickup_longitude < -180 OR p_pickup_longitude > 180))
     OR (p_drop_longitude IS NOT NULL AND (p_drop_longitude < -180 OR p_drop_longitude > 180))
     OR length(coalesce(p_pickup_place_id,'')) > 300
     OR length(coalesce(p_drop_place_id,'')) > 300 THEN
    RAISE EXCEPTION 'Invalid route coordinates or place identifiers';
  END IF;

  SELECT * INTO v_area FROM public.service_areas sa
   WHERE sa.active = true AND lower(p_pickup) LIKE '%' || lower(sa.locality) || '%'
   ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND OR v_area.area_type IS NULL THEN
    RAISE EXCEPTION 'Pickup locality is not configured with Hilly/Plain fare area by Admin';
  END IF;

  IF v_category IN ('scooter','bike') THEN
    IF p_booking_type <> 'local' THEN
      RAISE EXCEPTION 'Scooty और Bike केवल Local Ride Booking के लिए उपलब्ध हैं';
    END IF;
    IF v_area.two_wheeler_max_distance_km IS NULL THEN
      RAISE EXCEPTION 'इस Service Area में Scooty/Bike की अधिकतम दूरी Admin ने अभी सेट नहीं की है';
    END IF;
    IF p_distance_km > v_area.two_wheeler_max_distance_km THEN
      RAISE EXCEPTION 'Scooty/Bike की दूरी सीमा % km है। कृपया Car या Taxi चुनें', v_area.two_wheeler_max_distance_km;
    END IF;
  END IF;
  IF v_category = 'auto' AND (p_booking_type <> 'local' OR v_area.area_type <> 'plain' OR NOT v_area.local_auto_enabled) THEN
    RAISE EXCEPTION 'Auto service is available only for enabled Plain-area Local bookings';
  END IF;

  -- Quote helpers require an authenticated subject; this function is service-role-only
  -- and has already validated the customer ID, so set that subject transaction-locally.
  PERFORM set_config('request.jwt.claim.sub', p_customer_id::text, true);

  IF p_booking_type = 'outstation_personal' THEN
    IF v_category IN ('auto','bike','scooter') THEN
      RAISE EXCEPTION 'Auto, Bike और Scooter केवल Local सेवा के लिए हैं';
    END IF;
    IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL THEN
      RAISE EXCEPTION 'Outstation Personal के लिए Pickup GPS location जरूरी है';
    END IF;
    v_fare := public.customer_quote_nearest_driver_taxi_fare(
      p_pickup_latitude, p_pickup_longitude, p_pickup, p_vehicle_category, p_distance_km, 'auto'
    );
  ELSE
    v_fare := public.quote_taxi_fare(
      p_vehicle_category, v_area.area_type, p_distance_km, 0, p_scheduled_at, 0, 0, 0
    );
  END IF;

  INSERT INTO public.bookings(
    customer_id, booking_type, vehicle_category, pickup, drop_location,
    scheduled_at, status, fare_quote, fare_snapshot,
    pickup_latitude, pickup_longitude, drop_latitude, drop_longitude,
    pickup_place_id, drop_place_id
  ) VALUES (
    p_customer_id, p_booking_type, trim(p_vehicle_category), trim(p_pickup), trim(p_drop_location),
    p_scheduled_at, 'pending', (v_fare->>'total_fare')::numeric,
    v_fare || jsonb_build_object(
      'pickup_locality', v_area.locality,
      'district', v_area.district,
      'distance_km', p_distance_km,
      'distance_source', p_distance_source,
      'two_wheeler_max_distance_km', CASE WHEN v_category IN ('scooter','bike') THEN v_area.two_wheeler_max_distance_km ELSE NULL END,
      'quote_created_at', now()
    ),
    p_pickup_latitude, p_pickup_longitude, p_drop_latitude, p_drop_longitude,
    p_pickup_place_id, p_drop_place_id
  ) RETURNING id INTO v_id;

  INSERT INTO public.booking_events(booking_id, actor_id, event_type, details)
  VALUES (v_id, p_customer_id, 'booking_created',
    jsonb_build_object('fare_snapshot', v_fare, 'distance_source', p_distance_source));
  RETURN v_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text) TO service_role;

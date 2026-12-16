-- Enforce the Uttarakhand hill Sharing rule on the server:
-- vehicles with 9+ registered/RC passenger seats may publish at most 6 passenger seats;
-- their hill route fare must be at least Rs 2,800 for the driver route total.
CREATE OR REPLACE FUNCTION public.create_sharing_trip(
  p_vehicle_id uuid,
  p_pickup text,
  p_drop_location text,
  p_departure_at timestamp with time zone,
  p_total_seats integer,
  p_distance_km numeric,
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_drop_latitude double precision,
  p_drop_longitude double precision,
  p_pickup_place_id text,
  p_drop_place_id text,
  p_pickup_service_area_id uuid DEFAULT NULL::uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_trip_id uuid;
  v_vehicle_seats integer;
  v_rc_passenger_capacity integer;
  v_rc_capacity_verified boolean;
  v_fare_key text;
  v_area public.service_areas%ROWTYPE;
  v_fare_rule_id uuid;
  v_rate numeric;
  v_base numeric;
  v_min numeric;
  v_total_route_fare numeric;
  v_cutoff timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN
    RAISE EXCEPTION 'Pickup and drop are required';
  END IF;
  IF p_departure_at IS NULL OR p_departure_at < now() + interval '2 hours' THEN
    RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure';
  END IF;
  IF p_total_seats IS NULL OR p_total_seats <= 0
     OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
    RAISE EXCEPTION 'Valid route distance and seat count are required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id = auth.uid() AND d.verification_status = 'approved' AND d.online = true
  ) THEN RAISE EXCEPTION 'Only approved online drivers can publish sharing trips'; END IF;

  SELECT v.seats, v.rc_passenger_capacity, v.rc_capacity_verified,
    CASE v.rto_fare_category
      WHEN 'sadharan' THEN CASE WHEN v.ac_type = 'ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
      WHEN 'deluxe' THEN CASE WHEN v.ac_type = 'ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END
      WHEN 'luxury' THEN 'luxury_non_ac'
      WHEN 'super_luxury' THEN 'super_luxury_non_ac'
    END
  INTO v_vehicle_seats, v_rc_passenger_capacity, v_rc_capacity_verified, v_fare_key
  FROM public.vehicles v
  WHERE v.id = p_vehicle_id AND v.driver_id = auth.uid()
    AND v.active = true AND v.verification_status = 'approved'
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF v_rc_capacity_verified IS DISTINCT FROM true OR v_rc_passenger_capacity IS NULL OR v_rc_passenger_capacity <= 0 THEN
    RAISE EXCEPTION 'Admin must verify RC passenger capacity before publishing a Sharing Trip';
  END IF;
  IF p_total_seats > LEAST(v_vehicle_seats, v_rc_passenger_capacity) THEN
    RAISE EXCEPTION 'Seats exceed verified RC passenger capacity';
  END IF;
  IF GREATEST(v_vehicle_seats,v_rc_passenger_capacity) >= 9 AND p_total_seats > 6 THEN
    RAISE EXCEPTION '9-seater hill Sharing vehicles are limited to 6 passenger seats';
  END IF;
  IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Admin must approve this vehicle RTO fare category first'; END IF;

  IF p_pickup_service_area_id IS NOT NULL THEN
    SELECT * INTO v_area FROM public.service_areas
    WHERE id = p_pickup_service_area_id AND active = true;
  ELSE
    SELECT * INTO v_area FROM public.service_areas sa
    WHERE sa.active = true AND lower(p_pickup) LIKE '%' || lower(sa.locality) || '%'
    ORDER BY length(sa.locality) DESC LIMIT 1;
  END IF;
  IF NOT FOUND THEN RAISE EXCEPTION 'Sharing Trip के लिए Pickup Service Area Admin द्वारा निर्धारित होना जरूरी है'; END IF;
  IF lower(coalesce(v_area.area_type,'')) NOT IN ('hilly','plain') THEN
    RAISE EXCEPTION 'इस Pickup Service Area का Hilly/Plain वर्गीकरण Admin ने अभी सेट नहीं किया है';
  END IF;

  SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare
  INTO v_fare_rule_id, v_rate, v_base, v_min
  FROM public.fare_rules fr
  WHERE fr.active = true AND fr.area_type = lower(v_area.area_type)
    AND lower(fr.vehicle_category) = v_fare_key AND fr.active_from <= p_departure_at
  ORDER BY fr.active_from DESC, fr.created_at DESC LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Admin % fare rule is not configured for vehicle category %', lower(v_area.area_type), v_fare_key;
  END IF;

  IF NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL
     OR p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL
     OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN
    RAISE EXCEPTION 'Google Maps verified pickup and drop are required';
  END IF;

  v_total_route_fare := greatest(
    v_min,
    v_base + (p_distance_km * v_rate),
    CASE
      WHEN lower(v_area.area_type)='hilly'
       AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9
      THEN 2800::numeric
      ELSE 0::numeric
    END
  );
  v_cutoff := p_departure_at;

  INSERT INTO public.shared_taxi_trips(
    driver_id, vehicle_id, pickup, drop_location, departure_at, total_seats,
    available_seats, fare_per_seat, status, pickup_latitude, pickup_longitude,
    drop_latitude, drop_longitude, pickup_place_id, drop_place_id,
    pickup_service_area_id, pickup_district, pickup_locality, total_route_fare,
    fare_cutoff_at, fare_locked_at, fare_locked_seats
  ) VALUES (
    auth.uid(), p_vehicle_id, trim(p_pickup), trim(p_drop_location), p_departure_at,
    p_total_seats, p_total_seats, round(v_total_route_fare / p_total_seats, 2),
    'scheduled', p_pickup_latitude, p_pickup_longitude, p_drop_latitude,
    p_drop_longitude, p_pickup_place_id, p_drop_place_id, v_area.id,
    v_area.district, v_area.locality, v_total_route_fare, v_cutoff, NULL, NULL
  ) RETURNING id INTO v_trip_id;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES(auth.uid(), 'sharing_trip_published', 'shared_taxi_trip', v_trip_id,
    jsonb_build_object(
      'distance_km', p_distance_km, 'rto_fare_category', v_fare_key,
      'area_type', lower(v_area.area_type), 'pickup_service_area_id', v_area.id,
      'pickup_district', v_area.district, 'pickup_locality', v_area.locality,
      'fare_rule_id', v_fare_rule_id, 'fare_rate_per_km', v_rate,
      'base_fare', v_base, 'minimum_fare', v_min,
      'nine_seater_hill_minimum_applied',
        (lower(v_area.area_type)='hilly' AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9),
      'total_route_fare', v_total_route_fare,
      'rc_passenger_capacity', v_rc_passenger_capacity,
      'vehicle_registered_seats', v_vehicle_seats,
      'fare_cutoff_at', v_cutoff,
      'fare_basis', 'admin_pickup_area_terrain_fare_rule_x_google_route_distance'
    ));
  RETURN v_trip_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_sharing_trip(
  uuid,text,text,timestamp with time zone,integer,numeric,
  double precision,double precision,double precision,double precision,text,text,uuid
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(
  uuid,text,text,timestamp with time zone,integer,numeric,
  double precision,double precision,double precision,double precision,text,text,uuid
) TO authenticated;

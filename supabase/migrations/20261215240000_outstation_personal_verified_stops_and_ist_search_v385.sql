-- v385: Persist Personal Outstation intermediate stops only after server-side map and service-area verification.
ALTER TABLE public.outstation_personal_trips
  ADD COLUMN IF NOT EXISTS stops jsonb NOT NULL DEFAULT '[]'::jsonb;

-- Remove the legacy server RPC signature; the Edge Function now supplies verified stop metadata.
DROP FUNCTION IF EXISTS public.driver_publish_outstation_personal_trip_server_verified(
  uuid,uuid,text,text,timestamptz,numeric,text,text,double precision,double precision,double precision,double precision,text,text
);

CREATE OR REPLACE FUNCTION public.driver_publish_outstation_personal_trip_server_verified(
  p_driver_id uuid, p_vehicle_id uuid, p_pickup text, p_drop_location text,
  p_departure_at timestamptz, p_distance_km numeric,
  p_pickup_locality text, p_pickup_district text,
  p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_drop_latitude double precision, p_drop_longitude double precision,
  p_pickup_place_id text, p_drop_place_id text, p_stops jsonb DEFAULT '[]'::jsonb
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_rate numeric;
  v_fare numeric;
  v_id uuid;
  v_area public.service_areas%ROWTYPE;
  v_terrain text;
  v_stop jsonb;
BEGIN
  IF p_driver_id IS NULL THEN RAISE EXCEPTION 'Authenticated driver is required'; END IF;
  IF p_departure_at IS NULL OR p_departure_at <= now() THEN RAISE EXCEPTION 'Departure must be in the future'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL
     OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
    RAISE EXCEPTION 'Valid server-verified route and distance are required';
  END IF;
  IF jsonb_typeof(COALESCE(p_stops,'[]'::jsonb)) <> 'array' OR jsonb_array_length(COALESCE(p_stops,'[]'::jsonb)) > 2 THEN
    RAISE EXCEPTION 'अधिकतम 2 बीच के Stops जोड़ सकते हैं।';
  END IF;
  IF NULLIF(trim(p_pickup_locality),'') IS NULL OR NULLIF(trim(p_pickup_district),'') IS NULL THEN
    RAISE EXCEPTION 'Pickup का verified Locality और District आवश्यक है।';
  END IF;
  IF p_pickup_latitude IS NULL OR p_drop_latitude IS NULL OR p_pickup_longitude IS NULL OR p_drop_longitude IS NULL
     OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_drop_latitude NOT BETWEEN -90 AND 90
     OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_longitude NOT BETWEEN -180 AND 180
     OR NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL THEN
    RAISE EXCEPTION 'Verified map locations are required';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id=p_driver_id AND d.verification_status='approved' AND d.online=true) THEN
    RAISE EXCEPTION 'Only approved online drivers can publish Outstation Personal trips';
  END IF;

  SELECT * INTO v_area FROM public.service_areas sa
  WHERE sa.active=true AND lower(trim(sa.locality))=lower(trim(p_pickup_locality))
    AND lower(trim(sa.district))=lower(trim(p_pickup_district))
  ORDER BY sa.created_at DESC LIMIT 1;
  IF NOT FOUND OR lower(COALESCE(v_area.area_type,'')) NOT IN ('plain','hilly','maidaani','pahadi') THEN
    RAISE EXCEPTION 'Pickup क्षेत्र का Hilly/Plain प्रकार Admin द्वारा सेट नहीं है।';
  END IF;
  v_terrain := CASE WHEN lower(v_area.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END;

  FOR v_stop IN SELECT value FROM jsonb_array_elements(COALESCE(p_stops,'[]'::jsonb))
  LOOP
    IF NULLIF(trim(v_stop->>'address'),'') IS NULL OR NULLIF(trim(v_stop->>'place_id'),'') IS NULL
       OR NULLIF(trim(v_stop->>'locality'),'') IS NULL OR NULLIF(trim(v_stop->>'district'),'') IS NULL
       OR (v_stop->>'latitude') IS NULL OR (v_stop->>'longitude') IS NULL THEN
      RAISE EXCEPTION 'हर Stop की verified Map location और Admin Service Area जरूरी है।';
    END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.service_areas sa
      WHERE sa.active=true
        AND lower(trim(sa.locality))=lower(trim(v_stop->>'locality'))
        AND lower(trim(sa.district))=lower(trim(v_stop->>'district'))
    ) THEN
      RAISE EXCEPTION 'Stop % Admin के Active Service Area में नहीं है।', v_stop->>'address';
    END IF;
    IF (v_stop->>'latitude')::double precision NOT BETWEEN -90 AND 90
       OR (v_stop->>'longitude')::double precision NOT BETWEEN -180 AND 180 THEN
      RAISE EXCEPTION 'Stop की GPS coordinates सही नहीं हैं।';
    END IF;
  END LOOP;

  SELECT CASE WHEN v_terrain='hilly' THEN v.hill_rate_per_km ELSE v.plain_rate_per_km END
    INTO v_rate FROM public.vehicles v
   WHERE v.id=p_vehicle_id AND v.driver_id=p_driver_id
     AND v.active=true AND v.verification_status='approved'
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF v_rate IS NULL OR v_rate <= 0 THEN RAISE EXCEPTION 'इस क्षेत्र के लिए वाहन की सही प्रति KM दर Admin से सेट करवाएँ।'; END IF;

  v_fare := round(p_distance_km * v_rate, 2);
  INSERT INTO public.outstation_personal_trips(
    driver_id,vehicle_id,pickup,drop_location,departure_at,distance_km,total_fare,
    pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id,stops
  ) VALUES (
    p_driver_id,p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,p_distance_km,v_fare,
    p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,
    trim(p_pickup_place_id),trim(p_drop_place_id),COALESCE(p_stops,'[]'::jsonb)
  ) RETURNING id INTO v_id;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(p_driver_id,'outstation_personal_trip_published','outstation_personal_trip',v_id,
    jsonb_build_object('pickup',trim(p_pickup),'drop_location',trim(p_drop_location),
      'departure_at',p_departure_at,'distance_km',p_distance_km,'total_fare',v_fare,'stops',COALESCE(p_stops,'[]'::jsonb)));
  RETURN v_id;
END;
$$;

REVOKE ALL ON FUNCTION public.driver_publish_outstation_personal_trip_server_verified(
  uuid,uuid,text,text,timestamptz,numeric,text,text,double precision,double precision,double precision,double precision,text,text,jsonb
) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.driver_publish_outstation_personal_trip_server_verified(
  uuid,uuid,text,text,timestamptz,numeric,text,text,double precision,double precision,double precision,double precision,text,text,jsonb
) TO service_role;

-- Interpret the customer's selected calendar date in India Standard Time, not UTC.
CREATE OR REPLACE FUNCTION public.customer_list_outstation_personal_trips(
  p_pickup text, p_drop_location text, p_departure_date date
) RETURNS TABLE(
  trip_id uuid, driver_id uuid, vehicle_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, total_fare numeric,
  vehicle_category text, vehicle_model text, vehicle_registration text
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_start timestamptz;
  v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR p_departure_date IS NULL THEN
    RAISE EXCEPTION 'Pickup and departure date are required';
  END IF;
  v_start := (p_departure_date::timestamp AT TIME ZONE 'Asia/Kolkata');
  v_end := ((p_departure_date + 1)::timestamp AT TIME ZONE 'Asia/Kolkata');
  RETURN QUERY
  SELECT t.id,t.driver_id,t.vehicle_id,t.pickup,t.drop_location,t.departure_at,
         t.distance_km,t.total_fare,v.category,v.model,v.registration_number
  FROM public.outstation_personal_trips t
  JOIN public.vehicles v ON v.id=t.vehicle_id
  JOIN public.driver_profiles d ON d.user_id=t.driver_id
  WHERE t.status='scheduled' AND t.departure_at >= v_start AND t.departure_at < v_end
    AND lower(t.pickup) LIKE '%'||lower(trim(p_pickup))||'%'
    AND (NULLIF(trim(p_drop_location),'') IS NULL OR lower(t.drop_location) LIKE '%'||lower(trim(p_drop_location))||'%')
    AND d.verification_status='approved' AND d.online=true
    AND v.active=true AND v.verification_status='approved'
  ORDER BY t.departure_at ASC;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) TO authenticated;

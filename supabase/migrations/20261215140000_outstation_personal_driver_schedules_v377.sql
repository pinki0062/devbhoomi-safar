-- v377: Driver-published Outstation Personal schedules (separate from seat-based Sharing trips).
CREATE TABLE IF NOT EXISTS public.outstation_personal_trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE CASCADE,
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id) ON DELETE RESTRICT,
  pickup text NOT NULL,
  drop_location text NOT NULL,
  departure_at timestamptz NOT NULL,
  distance_km numeric(10,2) NOT NULL CHECK (distance_km > 0 AND distance_km <= 2000),
  total_fare numeric(12,2) NOT NULL CHECK (total_fare > 0),
  pickup_latitude double precision NOT NULL CHECK (pickup_latitude BETWEEN -90 AND 90),
  pickup_longitude double precision NOT NULL CHECK (pickup_longitude BETWEEN -180 AND 180),
  drop_latitude double precision NOT NULL CHECK (drop_latitude BETWEEN -90 AND 90),
  drop_longitude double precision NOT NULL CHECK (drop_longitude BETWEEN -180 AND 180),
  pickup_place_id text NOT NULL,
  drop_place_id text NOT NULL,
  status text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','booked','cancelled','completed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS outstation_personal_trips_search_idx
  ON public.outstation_personal_trips (status, departure_at, pickup);

CREATE TABLE IF NOT EXISTS public.outstation_personal_bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES public.outstation_personal_trips(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  driver_id uuid NOT NULL REFERENCES public.driver_profiles(user_id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','rejected','cancelled','completed')),
  fare_snapshot numeric(12,2) NOT NULL CHECK (fare_snapshot > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
-- Permit another customer to request this departure after a rejection/cancellation,
-- while allowing at most one pending or accepted request at any moment.
CREATE UNIQUE INDEX IF NOT EXISTS outstation_personal_bookings_one_active_per_trip_idx
  ON public.outstation_personal_bookings (trip_id)
  WHERE status IN ('pending','accepted');
ALTER TABLE public.outstation_personal_trips ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.outstation_personal_bookings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.outstation_personal_trips, public.outstation_personal_bookings FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.outstation_personal_trips, public.outstation_personal_bookings TO service_role;

CREATE OR REPLACE FUNCTION public.driver_publish_outstation_personal_trip(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_departure_at timestamptz,
  p_distance_km numeric, p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_drop_latitude double precision, p_drop_longitude double precision,
  p_pickup_place_id text, p_drop_place_id text
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_rate numeric; v_fare numeric; v_id uuid; v_area public.service_areas%ROWTYPE; v_terrain text;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_departure_at IS NULL OR p_departure_at <= now() THEN RAISE EXCEPTION 'Departure must be in the future'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL
     OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
    RAISE EXCEPTION 'Valid route and distance are required';
  END IF;
  IF p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_drop_latitude NOT BETWEEN -90 AND 90
     OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_longitude NOT BETWEEN -180 AND 180
     OR NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL THEN
    RAISE EXCEPTION 'Verified map locations are required';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true) THEN
    RAISE EXCEPTION 'Only approved online drivers can publish Outstation Personal trips';
  END IF;
  SELECT * INTO v_area FROM public.service_areas sa
   WHERE sa.active=true AND lower(trim(p_pickup)) LIKE '%'||lower(sa.locality)||'%'
   ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND OR lower(COALESCE(v_area.area_type,'')) NOT IN ('plain','hilly','maidaani','pahadi') THEN
    RAISE EXCEPTION 'Pickup क्षेत्र का Hilly/Plain प्रकार Admin द्वारा सेट नहीं है।';
  END IF;
  v_terrain := CASE WHEN lower(v_area.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END;
  SELECT CASE WHEN v_terrain='hilly' THEN v.hill_rate_per_km ELSE v.plain_rate_per_km END
    INTO v_rate FROM public.vehicles v
   WHERE v.id=p_vehicle_id AND v.driver_id=auth.uid()
     AND v.active=true AND v.verification_status='approved'
   FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF v_rate IS NULL OR v_rate <= 0 THEN RAISE EXCEPTION 'इस क्षेत्र के लिए वाहन की सही प्रति KM दर Admin से सेट करवाएँ।'; END IF;
  v_fare := round(p_distance_km * v_rate, 2);
  INSERT INTO public.outstation_personal_trips(
    driver_id,vehicle_id,pickup,drop_location,departure_at,distance_km,total_fare,
    pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id
  ) VALUES (
    auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,p_distance_km,v_fare,
    p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,trim(p_pickup_place_id),trim(p_drop_place_id)
  ) RETURNING id INTO v_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'outstation_personal_trip_published','outstation_personal_trip',v_id,
    jsonb_build_object('pickup',trim(p_pickup),'drop_location',trim(p_drop_location),
      'departure_at',p_departure_at,'distance_km',p_distance_km,'total_fare',v_fare));
  RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.driver_publish_outstation_personal_trip(uuid,text,text,timestamptz,numeric,double precision,double precision,double precision,double precision,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_publish_outstation_personal_trip(uuid,text,text,timestamptz,numeric,double precision,double precision,double precision,double precision,text,text) TO authenticated;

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
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR p_departure_date IS NULL THEN
    RAISE EXCEPTION 'Pickup and departure date are required';
  END IF;
  RETURN QUERY
  SELECT t.id,t.driver_id,t.vehicle_id,t.pickup,t.drop_location,t.departure_at,t.distance_km,t.total_fare,
         v.category,v.model,v.registration_number
  FROM public.outstation_personal_trips t
  JOIN public.vehicles v ON v.id=t.vehicle_id
  WHERE t.status='scheduled' AND t.departure_at >= p_departure_date::timestamptz
    AND t.departure_at < (p_departure_date + 1)::timestamptz
    AND lower(t.pickup) LIKE '%'||lower(trim(p_pickup))||'%'
    AND (NULLIF(trim(p_drop_location),'') IS NULL OR lower(t.drop_location) LIKE '%'||lower(trim(p_drop_location))||'%')
  ORDER BY t.departure_at ASC;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_list_outstation_personal_trips(text,text,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.customer_book_outstation_personal_trip(p_trip_id uuid)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_trip public.outstation_personal_trips%ROWTYPE; v_booking uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT * INTO v_trip FROM public.outstation_personal_trips
  WHERE id=p_trip_id AND status='scheduled' AND departure_at > now()
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'यह Outstation Personal गाड़ी अब उपलब्ध नहीं है।'; END IF;
  IF v_trip.driver_id=auth.uid() THEN RAISE EXCEPTION 'Driver अपनी ही Trip बुक नहीं कर सकता'; END IF;
  INSERT INTO public.outstation_personal_bookings(trip_id,customer_id,driver_id,fare_snapshot)
  VALUES(v_trip.id,auth.uid(),v_trip.driver_id,v_trip.total_fare)
  RETURNING id INTO v_booking;
  UPDATE public.outstation_personal_trips SET status='booked',updated_at=now() WHERE id=v_trip.id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'outstation_personal_trip_booked','outstation_personal_booking',v_booking,
    jsonb_build_object('trip_id',v_trip.id,'driver_id',v_trip.driver_id,'fare',v_trip.total_fare));
  RETURN v_booking;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_book_outstation_personal_trip(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_book_outstation_personal_trip(uuid) TO authenticated;

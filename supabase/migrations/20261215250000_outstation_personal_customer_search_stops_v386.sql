-- Return the verified intermediate stops with each customer-facing Personal departure.
-- This is a new migration; it has NOT been applied to the live Supabase project.
DROP FUNCTION IF EXISTS public.customer_list_outstation_personal_trips(text,text,date);

CREATE FUNCTION public.customer_list_outstation_personal_trips(
  p_pickup text, p_drop_location text, p_departure_date date
) RETURNS TABLE(
  trip_id uuid, driver_id uuid, vehicle_id uuid, pickup text, drop_location text,
  departure_at timestamptz, distance_km numeric, total_fare numeric,
  vehicle_category text, vehicle_model text, vehicle_registration text, stops jsonb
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
         t.distance_km,t.total_fare,v.category,v.model,v.registration_number,
         COALESCE(t.stops,'[]'::jsonb)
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

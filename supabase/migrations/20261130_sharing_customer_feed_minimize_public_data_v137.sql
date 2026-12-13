-- v137: remove broad public access to all scheduled Sharing Taxi trip rows.
DROP POLICY IF EXISTS "Public can view scheduled sharing trips" ON public.shared_taxi_trips;

DROP FUNCTION IF EXISTS public.customer_list_available_sharing_trips();

CREATE FUNCTION public.customer_list_available_sharing_trips()
RETURNS TABLE (
  id uuid,
  pickup text,
  drop_location text,
  departure_at timestamptz,
  total_seats integer,
  available_seats integer,
  fare_per_seat numeric,
  pickup_district text,
  pickup_locality text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Login required';
  END IF;

  RETURN QUERY
  SELECT
    t.id,
    t.pickup,
    t.drop_location,
    t.departure_at,
    t.total_seats,
    t.available_seats,
    t.fare_per_seat,
    t.pickup_district,
    t.pickup_locality
  FROM public.shared_taxi_trips t
  JOIN public.driver_profiles dp ON dp.user_id = t.driver_id
  JOIN public.vehicles v ON v.id = t.vehicle_id AND v.driver_id = t.driver_id
  JOIN public.service_areas sa ON sa.id = t.pickup_service_area_id
  WHERE t.status = 'scheduled'
    AND t.available_seats > 0
    AND t.departure_at >= now() + interval '2 hours'
    AND t.pickup_service_area_id IS NOT NULL
    AND sa.active = true
    AND dp.verification_status = 'approved'
    AND dp.online = true
    AND t.pickup_service_area_id = ANY(COALESCE(dp.service_areas, ARRAY[]::uuid[]))
    AND (
      cardinality(COALESCE(dp.admin_service_areas, ARRAY[]::uuid[])) = 0
      OR t.pickup_service_area_id = ANY(dp.admin_service_areas)
    )
    AND v.active = true
    AND v.verification_status = 'approved'
  ORDER BY t.departure_at ASC;
END;
$function$;

REVOKE ALL ON FUNCTION public.customer_list_available_sharing_trips() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_list_available_sharing_trips() TO authenticated;

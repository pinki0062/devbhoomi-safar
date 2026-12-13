CREATE OR REPLACE FUNCTION public.customer_get_taxi_driver_contact(p_booking_id uuid)
RETURNS TABLE(
  driver_name text,
  driver_phone text,
  vehicle_category text,
  vehicle_model text,
  vehicle_registration text,
  booking_status text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Login required';
  END IF;
  RETURN QUERY
  SELECT
    COALESCE(dp.full_name, 'Driver')::text,
    dp.phone::text,
    b.vehicle_category::text,
    v.make_model::text,
    v.registration_number::text,
    b.status::text
  FROM public.bookings b
  LEFT JOIN public.profiles dp ON dp.id=b.driver_id
  LEFT JOIN public.vehicles v ON v.id=b.vehicle_id
  WHERE b.id=p_booking_id
    AND b.customer_id=auth.uid()
    AND b.driver_id IS NOT NULL
    AND b.status IN ('accepted','driver_arriving','ongoing');
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active assigned taxi ride not found';
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_get_taxi_driver_contact(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_get_taxi_driver_contact(uuid) TO authenticated;

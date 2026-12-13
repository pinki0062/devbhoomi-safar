CREATE OR REPLACE FUNCTION public.admin_get_taxi_setup_readiness()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_result jsonb;
BEGIN
  IF auth.uid() IS NULL OR NOT (
    private.admin_has_permission('service_area_management')
    OR private.admin_has_permission('fare_management')
    OR private.admin_has_permission('driver_verification')
  ) THEN
    RAISE EXCEPTION 'Taxi setup readiness permission required';
  END IF;

  SELECT jsonb_build_object(
    'service_areas', jsonb_build_object(
      'active', (SELECT count(*) FROM public.service_areas WHERE active=true),
      'terrain_configured', (SELECT count(*) FROM public.service_areas WHERE active=true AND area_type IN ('hilly','plain')),
      'terrain_pending', (SELECT count(*) FROM public.service_areas WHERE active=true AND (area_type IS NULL OR area_type NOT IN ('hilly','plain')))
    ),
    'fare_rules', jsonb_build_object(
      'active', (SELECT count(*) FROM public.fare_rules WHERE active=true),
      'hilly_active', (SELECT count(*) FROM public.fare_rules WHERE active=true AND area_type='hilly'),
      'plain_active', (SELECT count(*) FROM public.fare_rules WHERE active=true AND area_type='plain'),
      'coverage', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('area_type',area_type,'vehicle_category',vehicle_category,'active_from',active_from)
          ORDER BY area_type,vehicle_category)
        FROM public.fare_rules WHERE active=true
      ), '[]'::jsonb)
    ),
    'drivers', jsonb_build_object(
      'total', (SELECT count(*) FROM public.driver_profiles),
      'approved', (SELECT count(*) FROM public.driver_profiles WHERE verification_status='approved'),
      'approved_online', (SELECT count(*) FROM public.driver_profiles WHERE verification_status='approved' AND online=true),
      'approved_without_area', (SELECT count(*) FROM public.driver_profiles
        WHERE verification_status='approved'
          AND cardinality(CASE WHEN cardinality(admin_service_areas)>0 THEN admin_service_areas ELSE service_areas END)=0)
    ),
    'vehicles', jsonb_build_object(
      'total', (SELECT count(*) FROM public.vehicles),
      'approved_active', (SELECT count(*) FROM public.vehicles WHERE verification_status='approved' AND active=true)
    ),
    'bookings', jsonb_build_object(
      'total', (SELECT count(*) FROM public.bookings),
      'pending', (SELECT count(*) FROM public.bookings WHERE status='pending'),
      'active', (SELECT count(*) FROM public.bookings WHERE status IN ('accepted','driver_arriving','ongoing'))
    )
  ) INTO v_result;

  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_get_taxi_setup_readiness() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_taxi_setup_readiness() TO authenticated;

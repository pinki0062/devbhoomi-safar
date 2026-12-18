-- Parcel route discovery across Personal Outstation and Sharing trips.
-- Additive only: legacy shared_trip_id and OTP flow remain untouched.
CREATE OR REPLACE FUNCTION public.customer_list_available_parcel_routes(
  p_pickup_latitude double precision,
  p_pickup_longitude double precision,
  p_drop_latitude double precision,
  p_drop_longitude double precision,
  p_scheduled_at timestamptz
)
RETURNS TABLE(
  source_type text, source_id uuid, driver_id uuid, vehicle_id uuid,
  pickup text, drop_location text, departure_at timestamptz,
  vehicle_category text, vehicle_registration text,
  pickup_deviation_km numeric, drop_deviation_km numeric
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.platform_service_settings
    WHERE service_key='parcel' AND enabled=true)
    OR NOT EXISTS (SELECT 1 FROM public.platform_service_settings
    WHERE service_key='outstation_taxi' AND enabled=true) THEN
    RAISE EXCEPTION 'Parcel या Outstation सेवा Admin द्वारा बंद है';
  END IF;
  IF p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180
    OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
    OR p_scheduled_at IS NULL OR p_scheduled_at < now() THEN
    RAISE EXCEPTION 'Valid pickup/drop coordinates and future date are required';
  END IF;
  RETURN QUERY
  WITH candidates AS (
    SELECT 'personal'::text stype, r.id sid, r.driver_id did, r.vehicle_id vid,
      r.pickup pu, r.drop_location dr, r.departure_at dep, v.category cat,
      v.registration_number reg,
      (6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)
        +cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))
        *power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))::numeric pdev,
      (6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)
        +cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))
        *power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2))))::numeric ddev
    FROM public.driver_personal_outstation_routes r
    JOIN public.driver_profiles dp ON dp.user_id=r.driver_id AND dp.verification_status='approved' AND dp.online=true
    JOIN public.vehicles v ON v.id=r.vehicle_id AND v.active=true AND v.verification_status='approved' AND v.rc_capacity_verified=true
    JOIN public.driver_subscriptions ds ON ds.driver_id=r.driver_id
      AND (ds.exempt_by_admin=true OR (ds.status='trialing' AND ds.trial_ends_at>now())
        OR (ds.status='active' AND ds.current_period_end>now()))
    WHERE r.active=true AND r.departure_at BETWEEN p_scheduled_at-interval '60 minutes' AND p_scheduled_at+interval '60 minutes'
      AND r.departure_at>=now()+interval '15 minutes'
    UNION ALL
    SELECT 'sharing'::text, t.id, t.driver_id, t.vehicle_id, t.pickup, t.drop_location,
      t.departure_at, v.category, v.registration_number,
      (6371*2*asin(sqrt(power(sin(radians(t.pickup_latitude-p_pickup_latitude)/2),2)
        +cos(radians(p_pickup_latitude))*cos(radians(t.pickup_latitude))
        *power(sin(radians(t.pickup_longitude-p_pickup_longitude)/2),2))))::numeric,
      (6371*2*asin(sqrt(power(sin(radians(t.drop_latitude-p_drop_latitude)/2),2)
        +cos(radians(p_drop_latitude))*cos(radians(t.drop_latitude))
        *power(sin(radians(t.drop_longitude-p_drop_longitude)/2),2))))::numeric
    FROM public.shared_taxi_trips t
    JOIN public.driver_profiles dp ON dp.user_id=t.driver_id AND dp.verification_status='approved' AND dp.online=true
    JOIN public.vehicles v ON v.id=t.vehicle_id AND v.active=true AND v.verification_status='approved' AND v.rc_capacity_verified=true
    JOIN public.driver_subscriptions ds ON ds.driver_id=t.driver_id
      AND (ds.exempt_by_admin=true OR (ds.status='trialing' AND ds.trial_ends_at>now())
        OR (ds.status='active' AND ds.current_period_end>now()))
    WHERE t.status='scheduled' AND t.available_seats>0
      AND t.departure_at BETWEEN p_scheduled_at-interval '60 minutes' AND p_scheduled_at+interval '60 minutes'
      AND t.departure_at>=now()+interval '15 minutes'
      AND t.pickup_latitude IS NOT NULL AND t.drop_latitude IS NOT NULL
  )
  SELECT c.stype,c.sid,c.did,c.vid,c.pu,c.dr,c.dep,c.cat,c.reg,
    round(c.pdev,2),round(c.ddev,2)
  FROM candidates c
  WHERE c.pdev<=10 AND c.ddev<=10
  ORDER BY c.pdev+c.ddev,c.dep
  LIMIT 100;
END;
$$;
REVOKE ALL ON FUNCTION public.customer_list_available_parcel_routes(double precision,double precision,double precision,double precision,timestamptz) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_list_available_parcel_routes(double precision,double precision,double precision,double precision,timestamptz) TO authenticated,service_role;

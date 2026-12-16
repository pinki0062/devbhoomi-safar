-- v391: Separate Driver-declared Personal Outstation route availability.
CREATE TABLE IF NOT EXISTS public.driver_personal_outstation_routes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id) ON DELETE CASCADE,
  pickup text NOT NULL, drop_location text NOT NULL,
  pickup_place_id text NOT NULL, drop_place_id text NOT NULL,
  pickup_latitude double precision NOT NULL, pickup_longitude double precision NOT NULL,
  drop_latitude double precision NOT NULL, drop_longitude double precision NOT NULL,
  departure_at timestamptz NOT NULL, distance_km numeric NOT NULL,
  route_duration_minutes integer NOT NULL, active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT personal_route_distance_valid CHECK (distance_km > 0 AND distance_km <= 2000),
  CONSTRAINT personal_route_duration_valid CHECK (route_duration_minutes > 0 AND route_duration_minutes <= 2880),
  CONSTRAINT personal_route_coords_valid CHECK (
    pickup_latitude BETWEEN -90 AND 90 AND pickup_longitude BETWEEN -180 AND 180
    AND drop_latitude BETWEEN -90 AND 90 AND drop_longitude BETWEEN -180 AND 180
  )
);
CREATE INDEX IF NOT EXISTS driver_personal_routes_match_idx ON public.driver_personal_outstation_routes (active, departure_at, driver_id);
CREATE INDEX IF NOT EXISTS driver_personal_routes_vehicle_idx ON public.driver_personal_outstation_routes (vehicle_id, active);
ALTER TABLE public.driver_personal_outstation_routes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS driver_read_own_personal_outstation_routes ON public.driver_personal_outstation_routes;
CREATE POLICY driver_read_own_personal_outstation_routes ON public.driver_personal_outstation_routes FOR SELECT TO authenticated USING (driver_id = auth.uid());
REVOKE ALL ON public.driver_personal_outstation_routes FROM anon, authenticated;
GRANT SELECT ON public.driver_personal_outstation_routes TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_publish_personal_outstation_route(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_pickup_place_id text, p_drop_place_id text,
  p_pickup_latitude double precision, p_pickup_longitude double precision, p_drop_latitude double precision, p_drop_longitude double precision,
  p_departure_at timestamptz, p_distance_km numeric, p_route_duration_minutes integer
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_driver uuid := auth.uid(); v_route_id uuid; v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
  IF v_driver IS NULL THEN RAISE EXCEPTION 'पहले Driver OTP Login करें'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver AND dp.verification_status='approved' AND dp.online=true) THEN
    RAISE EXCEPTION 'Approved और Online Driver होना जरूरी है'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=v_driver AND v.active=true AND v.verification_status='approved'
    AND v.rc_capacity_verified=true AND v.rc_passenger_capacity>=2 AND lower(v.category) NOT IN ('bike','scooter','auto')) THEN
    RAISE EXCEPTION 'केवल Approved Car/Taxi और verified RC capacity वाला वाहन चुनें'; END IF;
  IF nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL OR nullif(trim(p_pickup_place_id),'') IS NULL OR nullif(trim(p_drop_place_id),'') IS NULL
    OR length(p_pickup)>300 OR length(p_drop_location)>300 OR length(p_pickup_place_id)>300 OR length(p_drop_place_id)>300
    OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
    OR p_departure_at < now()+interval '15 minutes' OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000
    OR p_route_duration_minutes IS NULL OR p_route_duration_minutes<=0 OR p_route_duration_minutes>2880 THEN
    RAISE EXCEPTION 'Route, Google Places location, future departure और verified distance/time सही भरें'; END IF;
  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver FOR UPDATE;
  IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT (v_sub.status='active' AND v_sub.current_period_end>now())) THEN
    RAISE EXCEPTION 'Driver subscription active होना जरूरी है'; END IF;
  UPDATE public.driver_personal_outstation_routes SET active=false,updated_at=now()
    WHERE driver_id=v_driver AND vehicle_id=p_vehicle_id AND active=true AND departure_at BETWEEN p_departure_at-interval '90 minutes' AND p_departure_at+interval '90 minutes';
  INSERT INTO public.driver_personal_outstation_routes(driver_id,vehicle_id,pickup,drop_location,pickup_place_id,drop_place_id,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,departure_at,distance_km,route_duration_minutes)
  VALUES(v_driver,p_vehicle_id,trim(p_pickup),trim(p_drop_location),trim(p_pickup_place_id),trim(p_drop_place_id),p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_departure_at,p_distance_km,p_route_duration_minutes)
  RETURNING id INTO v_route_id;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver,'personal_outstation_route_published','driver_personal_outstation_routes',v_route_id,jsonb_build_object('vehicle_id',p_vehicle_id,'pickup',p_pickup,'drop_location',p_drop_location,'departure_at',p_departure_at));
  RETURN v_route_id;
END $$;
REVOKE ALL ON FUNCTION public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_publish_personal_outstation_route(uuid,text,text,text,text,double precision,double precision,double precision,double precision,timestamptz,numeric,integer) TO authenticated;
CREATE OR REPLACE FUNCTION public.driver_list_my_personal_outstation_routes()
RETURNS SETOF public.driver_personal_outstation_routes LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$ SELECT * FROM public.driver_personal_outstation_routes WHERE driver_id=auth.uid() ORDER BY departure_at DESC LIMIT 100 $$;
REVOKE ALL ON FUNCTION public.driver_list_my_personal_outstation_routes() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_personal_outstation_routes() TO authenticated;
CREATE OR REPLACE FUNCTION public.driver_deactivate_personal_outstation_route(p_route_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
BEGIN UPDATE public.driver_personal_outstation_routes SET active=false,updated_at=now() WHERE id=p_route_id AND driver_id=auth.uid() AND active=true; RETURN FOUND; END $$;
REVOKE ALL ON FUNCTION public.driver_deactivate_personal_outstation_route(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_deactivate_personal_outstation_route(uuid) TO authenticated;

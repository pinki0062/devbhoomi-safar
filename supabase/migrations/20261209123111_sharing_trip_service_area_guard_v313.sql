CREATE OR REPLACE FUNCTION public.guard_shared_taxi_trip_service_areas()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE v_pickup public.service_areas%ROWTYPE; v_drop public.service_areas%ROWTYPE;
BEGIN
  SELECT * INTO v_pickup FROM public.service_areas sa
   WHERE sa.active=true AND lower(trim(NEW.pickup)) LIKE '%'||lower(trim(sa.locality))||'%'
   ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sharing pickup locality is not enabled in Admin Uttarakhand service areas';
  END IF;
  SELECT * INTO v_drop FROM public.service_areas sa
   WHERE sa.active=true AND lower(trim(NEW.drop_location)) LIKE '%'||lower(trim(sa.locality))||'%'
   ORDER BY length(sa.locality) DESC LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Sharing destination locality is not enabled in Admin Uttarakhand service areas';
  END IF;
  NEW.pickup_service_area_id := v_pickup.id;
  NEW.pickup_district := v_pickup.district;
  NEW.pickup_locality := v_pickup.locality;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS shared_taxi_trip_service_area_guard ON public.shared_taxi_trips;
CREATE TRIGGER shared_taxi_trip_service_area_guard
BEFORE INSERT OR UPDATE OF pickup,drop_location ON public.shared_taxi_trips
FOR EACH ROW EXECUTE FUNCTION public.guard_shared_taxi_trip_service_areas();
REVOKE ALL ON FUNCTION public.guard_shared_taxi_trip_service_areas() FROM PUBLIC,anon,authenticated;

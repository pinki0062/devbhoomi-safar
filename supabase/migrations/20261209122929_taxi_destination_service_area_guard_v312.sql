-- Require Local and Outstation Personal destination localities to be enabled by Admin.
CREATE OR REPLACE FUNCTION public.guard_taxi_booking_destination_in_service_area()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_destination_area public.service_areas%ROWTYPE;
BEGIN
  IF NEW.booking_type IN ('local','outstation_personal') THEN
    SELECT * INTO v_destination_area FROM public.service_areas sa
     WHERE sa.active=true AND lower(trim(NEW.drop_location)) LIKE '%'||lower(trim(sa.locality))||'%'
     ORDER BY length(sa.locality) DESC LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Destination locality is not enabled in Uttarakhand service areas. Admin must add/activate this locality first.'; END IF;
  END IF;
  RETURN NEW;
END; $$;
DROP TRIGGER IF EXISTS taxi_booking_destination_service_area_guard ON public.bookings;
CREATE TRIGGER taxi_booking_destination_service_area_guard BEFORE INSERT OR UPDATE OF booking_type,drop_location ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.guard_taxi_booking_destination_in_service_area();
REVOKE ALL ON FUNCTION public.guard_taxi_booking_destination_in_service_area() FROM PUBLIC,anon,authenticated;

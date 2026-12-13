CREATE OR REPLACE FUNCTION public.notify_taxi_booking_status_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $function$
DECLARE
  v_title text;
  v_body text;
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    v_title := CASE NEW.status
      WHEN 'accepted' THEN 'Driver मिल गया / Driver assigned'
      WHEN 'driver_arriving' THEN 'Driver रास्ते में है / Driver arriving'
      WHEN 'ongoing' THEN 'आपकी यात्रा शुरू हुई / Ride started'
      WHEN 'completed' THEN 'यात्रा पूरी हुई / Ride completed'
      WHEN 'cancelled' THEN 'बुकिंग रद्द / Booking cancelled'
      ELSE 'बुकिंग अपडेट / Booking update'
    END;
    v_body := CASE NEW.status
      WHEN 'accepted' THEN 'आपकी टैक्सी बुकिंग Driver ने स्वीकार कर ली है।'
      WHEN 'driver_arriving' THEN 'Driver आपके Pickup स्थान की ओर आ रहा है।'
      WHEN 'ongoing' THEN 'आपकी यात्रा शुरू हो गई है। सुरक्षित यात्रा करें।'
      WHEN 'completed' THEN 'आपकी टैक्सी यात्रा पूरी हो गई है।'
      WHEN 'cancelled' THEN 'आपकी टैक्सी बुकिंग रद्द कर दी गई है।'
      ELSE 'आपकी टैक्सी बुकिंग की स्थिति अपडेट हुई है।'
    END;
    INSERT INTO public.notifications(user_id,title,body)
    VALUES(NEW.customer_id,v_title,v_body);

    IF NEW.driver_id IS NOT NULL AND NEW.driver_id IS DISTINCT FROM OLD.driver_id THEN
      INSERT INTO public.notifications(user_id,title,body)
      VALUES(NEW.driver_id,'नई Ride मिली / Ride assigned',
        'एक टैक्सी बुकिंग आपको आवंटित हुई है। Pickup और Drop विवरण देखें।');
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_notify_taxi_booking_status_change ON public.bookings;
CREATE TRIGGER trg_notify_taxi_booking_status_change
AFTER UPDATE OF status, driver_id ON public.bookings
FOR EACH ROW EXECUTE FUNCTION public.notify_taxi_booking_status_change();

REVOKE ALL ON FUNCTION public.notify_taxi_booking_status_change() FROM PUBLIC,anon,authenticated;

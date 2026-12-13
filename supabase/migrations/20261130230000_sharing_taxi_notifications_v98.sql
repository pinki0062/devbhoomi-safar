CREATE OR REPLACE FUNCTION public.notify_sharing_taxi_activity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public','pg_temp'
AS $$
DECLARE
  v_driver_id uuid;
  v_customer_id uuid;
  v_status text;
  v_pickup text;
  v_drop text;
  v_title text;
  v_body text;
  v_row record;
BEGIN
  IF TG_TABLE_NAME = 'shared_taxi_bookings' THEN
    IF TG_OP = 'INSERT' THEN
      SELECT t.driver_id,t.pickup,t.drop_location INTO v_driver_id,v_pickup,v_drop
      FROM public.shared_taxi_trips t WHERE t.id=NEW.trip_id;
      IF v_driver_id IS NOT NULL THEN
        INSERT INTO public.notifications(user_id,title,body)
        VALUES(v_driver_id,'नई Sharing Taxi Booking / New passenger booking',
          'एक Passenger ने आपकी Sharing Taxi में सीट बुक की है: ' || NEW.seats_booked::text || ' सीट। ' ||
          COALESCE(v_pickup,'') || ' → ' || COALESCE(v_drop,''));
      END IF;
      INSERT INTO public.notifications(user_id,title,body)
      VALUES(NEW.customer_id,'Sharing Taxi Booking Confirmed / बुकिंग पक्की',
        'आपकी ' || NEW.seats_booked::text || ' सीट की Sharing Taxi Booking Confirm हो गई है। ' ||
        COALESCE(v_pickup,'') || ' → ' || COALESCE(v_drop,''));
    ELSIF TG_OP = 'UPDATE' AND NEW.status IS DISTINCT FROM OLD.status AND NEW.status='cancelled' THEN
      SELECT t.driver_id,t.status,t.pickup,t.drop_location INTO v_driver_id,v_status,v_pickup,v_drop
      FROM public.shared_taxi_trips t WHERE t.id=NEW.trip_id;
      IF v_driver_id IS NOT NULL AND v_status <> 'cancelled' THEN
        INSERT INTO public.notifications(user_id,title,body)
        VALUES(v_driver_id,'Sharing Taxi Booking Cancelled / Passenger ने बुकिंग रद्द की',
          'एक Passenger ने ' || OLD.seats_booked::text || ' सीट की बुकिंग रद्द की है। ' ||
          COALESCE(v_pickup,'') || ' → ' || COALESCE(v_drop,''));
      END IF;
    END IF;
    RETURN NEW;
  ELSIF TG_TABLE_NAME = 'shared_taxi_trips' THEN
    IF TG_OP = 'UPDATE' AND NEW.status IS DISTINCT FROM OLD.status THEN
      v_title := CASE NEW.status
        WHEN 'started' THEN 'Sharing Taxi Trip Started / यात्रा शुरू'
        WHEN 'completed' THEN 'Sharing Taxi Trip Completed / यात्रा पूरी'
        WHEN 'cancelled' THEN 'Sharing Taxi Trip Cancelled / यात्रा रद्द'
        ELSE 'Sharing Taxi Trip Updated / यात्रा अपडेट'
      END;
      v_body := CASE NEW.status
        WHEN 'started' THEN 'आपकी Sharing Taxi यात्रा शुरू हो गई है। सुरक्षित यात्रा करें।'
        WHEN 'completed' THEN 'आपकी Sharing Taxi यात्रा पूरी हो गई है।'
        WHEN 'cancelled' THEN 'Driver ने Sharing Taxi Trip रद्द कर दी है। कृपया दूसरी यात्रा चुनें।'
        ELSE 'आपकी Sharing Taxi Trip की स्थिति अपडेट हुई है।'
      END;
      FOR v_row IN
        SELECT DISTINCT b.customer_id FROM public.shared_taxi_bookings b
        WHERE b.trip_id=NEW.id AND b.status='confirmed'
      LOOP
        INSERT INTO public.notifications(user_id,title,body)
        VALUES(v_row.customer_id,v_title,v_body || ' ' || COALESCE(NEW.pickup,'') || ' → ' || COALESCE(NEW.drop_location,''));
      END LOOP;
    END IF;
    RETURN NEW;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.notify_sharing_taxi_activity() FROM PUBLIC;
DROP TRIGGER IF EXISTS trg_notify_sharing_booking_insert ON public.shared_taxi_bookings;
CREATE TRIGGER trg_notify_sharing_booking_insert AFTER INSERT ON public.shared_taxi_bookings
FOR EACH ROW EXECUTE FUNCTION public.notify_sharing_taxi_activity();
DROP TRIGGER IF EXISTS trg_notify_sharing_booking_cancelled ON public.shared_taxi_bookings;
CREATE TRIGGER trg_notify_sharing_booking_cancelled AFTER UPDATE OF status ON public.shared_taxi_bookings
FOR EACH ROW EXECUTE FUNCTION public.notify_sharing_taxi_activity();
DROP TRIGGER IF EXISTS trg_notify_sharing_trip_status ON public.shared_taxi_trips;
CREATE TRIGGER trg_notify_sharing_trip_status AFTER UPDATE OF status ON public.shared_taxi_trips
FOR EACH ROW EXECUTE FUNCTION public.notify_sharing_taxi_activity();

CREATE OR REPLACE FUNCTION public.create_sharing_trip(p_vehicle_id uuid,p_pickup text,p_drop_location text,p_departure_at timestamptz,p_total_seats integer,p_fare_per_seat numeric)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_trip_id uuid; v_vehicle_seats integer;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL THEN RAISE EXCEPTION 'Pickup and drop are required'; END IF;
 IF p_departure_at IS NULL OR p_departure_at < now()+interval '2 hours' THEN RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure'; END IF;
 IF p_total_seats IS NULL OR p_total_seats <= 0 OR p_fare_per_seat IS NULL OR p_fare_per_seat <= 0 THEN RAISE EXCEPTION 'Invalid seats or fare'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved' AND d.online=true) THEN RAISE EXCEPTION 'Only approved online drivers can publish sharing trips'; END IF;
 SELECT v.seats INTO v_vehicle_seats FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=auth.uid() AND v.active=true FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Active vehicle not found'; END IF;
 IF p_total_seats > v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;
 INSERT INTO public.shared_taxi_trips(driver_id,vehicle_id,pickup,drop_location,departure_at,total_seats,available_seats,fare_per_seat,status)
 VALUES(auth.uid(),p_vehicle_id,trim(p_pickup),trim(p_drop_location),p_departure_at,p_total_seats,p_total_seats,p_fare_per_seat,'scheduled') RETURNING id INTO v_trip_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'sharing_trip_published','shared_taxi_trip',v_trip_id,jsonb_build_object('departure_at',p_departure_at,'total_seats',p_total_seats));
 RETURN v_trip_id;
END;$function$;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric) TO authenticated;

CREATE OR REPLACE FUNCTION public.book_sharing_seats(p_trip_id uuid,p_seats integer)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $function$
DECLARE v_trip public.shared_taxi_trips%ROWTYPE; v_booking_id uuid;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_seats IS NULL OR p_seats<=0 OR p_seats>12 THEN RAISE EXCEPTION 'Select 1 to 12 seats'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=auth.uid()) THEN RAISE EXCEPTION 'Customer profile not found'; END IF;
 UPDATE public.shared_taxi_trips SET available_seats=available_seats-p_seats
 WHERE id=p_trip_id AND status='scheduled' AND departure_at>=now()+interval '2 hours' AND available_seats>=p_seats
 RETURNING * INTO v_trip;
 IF NOT FOUND THEN RAISE EXCEPTION 'Trip unavailable, insufficient seats, or booking is less than 2 hours before departure'; END IF;
 INSERT INTO public.shared_taxi_bookings(trip_id,customer_id,seats_booked,amount,status)
 VALUES(v_trip.id,auth.uid(),p_seats,v_trip.fare_per_seat*p_seats,'confirmed') RETURNING id INTO v_booking_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'sharing_seats_booked','shared_taxi_booking',v_booking_id,jsonb_build_object('trip_id',v_trip.id,'seats',p_seats));
 RETURN v_booking_id;
END;$function$;
REVOKE ALL ON FUNCTION public.book_sharing_seats(uuid,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seats(uuid,integer) TO authenticated;

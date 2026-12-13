DROP FUNCTION IF EXISTS public.get_my_sharing_bookings();
CREATE FUNCTION public.get_my_sharing_bookings()
RETURNS TABLE(booking_id uuid,trip_id uuid,pickup text,drop_location text,departure_at timestamptz,seats_booked integer,amount numeric,booking_status text,trip_status text,created_at timestamptz,driver_id uuid,pickup_district text,pickup_locality text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
 SELECT b.id,b.trip_id,t.pickup,t.drop_location,t.departure_at,b.seats_booked,b.amount,b.status,t.status,b.created_at,t.driver_id,t.pickup_district,t.pickup_locality
 FROM public.shared_taxi_bookings b JOIN public.shared_taxi_trips t ON t.id=b.trip_id
 WHERE auth.uid() IS NOT NULL AND b.customer_id=auth.uid() ORDER BY b.created_at DESC;
$function$;
REVOKE ALL ON FUNCTION public.get_my_sharing_bookings() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.get_my_sharing_bookings() TO authenticated;

DROP FUNCTION IF EXISTS public.driver_list_my_sharing_trips();
CREATE FUNCTION public.driver_list_my_sharing_trips()
RETURNS TABLE(trip_id uuid,pickup text,drop_location text,departure_at timestamptz,total_seats integer,available_seats integer,fare_per_seat numeric,trip_status text,confirmed_bookings bigint,booked_seats bigint,pickup_district text,pickup_locality text,cancelled_bookings bigint,cancelled_seats bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
 SELECT t.id,t.pickup,t.drop_location,t.departure_at,t.total_seats,t.available_seats,t.fare_per_seat,t.status,
  count(b.id) FILTER(WHERE b.status='confirmed'),coalesce(sum(b.seats_booked) FILTER(WHERE b.status='confirmed'),0),
  t.pickup_district,t.pickup_locality,count(b.id) FILTER(WHERE b.status='cancelled'),
  coalesce(sum(b.seats_booked) FILTER(WHERE b.status='cancelled'),0)
 FROM public.shared_taxi_trips t LEFT JOIN public.shared_taxi_bookings b ON b.trip_id=t.id
 WHERE auth.uid() IS NOT NULL AND t.driver_id=auth.uid()
 GROUP BY t.id ORDER BY t.departure_at DESC;
$function$;
REVOKE ALL ON FUNCTION public.driver_list_my_sharing_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_sharing_trips() TO authenticated;

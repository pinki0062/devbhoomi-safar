CREATE OR REPLACE FUNCTION public.driver_list_trip_parcels()
RETURNS SETOF public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_driver uuid:=auth.uid(); BEGIN
 IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver AND dp.verification_status='approved') THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;
 RETURN QUERY SELECT pb.* FROM public.parcel_bookings pb JOIN public.shared_taxi_trips st ON st.id=pb.shared_trip_id JOIN public.vehicles v ON v.id=st.vehicle_id
 WHERE st.driver_id=v_driver AND st.status IN ('scheduled','started') AND v.active=true AND v.verification_status='approved' AND pb.status IN ('accepted','picked_up','in_transit') ORDER BY st.departure_at,pb.created_at;
END; $$;
REVOKE ALL ON FUNCTION public.driver_list_trip_parcels() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.driver_list_trip_parcels() TO authenticated;

CREATE OR REPLACE FUNCTION public.customer_start_parcel_driver_requests(
  p_booking_id uuid, p_source_type text, p_source_id uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_booking public.parcel_bookings%ROWTYPE; v_selected record; v_first public.parcel_driver_requests%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_source_type NOT IN ('personal','sharing') OR p_source_id IS NULL THEN RAISE EXCEPTION 'Invalid selected Outstation vehicle'; END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings
    WHERE id=p_booking_id AND customer_id=auth.uid() FOR UPDATE;
  IF NOT FOUND OR v_booking.status<>'pending' THEN RAISE EXCEPTION 'Pending Parcel booking not found'; END IF;
  IF v_booking.pickup_latitude IS NULL OR v_booking.pickup_longitude IS NULL
     OR v_booking.drop_latitude IS NULL OR v_booking.drop_longitude IS NULL THEN
    RAISE EXCEPTION 'Mapped Pickup and Drop coordinates are required';
  END IF;
  IF EXISTS(SELECT 1 FROM public.parcel_driver_requests WHERE parcel_booking_id=p_booking_id) THEN
    RAISE EXCEPTION 'Driver requests already created for this Parcel';
  END IF;
  IF nullif(v_booking.parcel_details->>'pickup_departure_at','') IS NULL THEN
    RAISE EXCEPTION 'Selected route departure time is required';
  END IF;
  SELECT * INTO v_selected FROM public.customer_list_available_parcel_routes(
    v_booking.pickup_latitude,v_booking.pickup_longitude,
    v_booking.drop_latitude,v_booking.drop_longitude,
    (v_booking.parcel_details->>'pickup_departure_at')::timestamptz
  ) r WHERE r.source_type=p_source_type AND r.source_id=p_source_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Selected Outstation vehicle is no longer eligible'; END IF;

  INSERT INTO public.parcel_driver_requests(
    parcel_booking_id,candidate_order,driver_id,vehicle_id,source_type,source_id,departure_at,status
  )
  SELECT p_booking_id,row_number() OVER (ORDER BY (r.source_type=p_source_type AND r.source_id=p_source_id) DESC,
       r.departure_at,r.pickup_deviation_km+r.drop_deviation_km),
       r.driver_id,r.vehicle_id,r.source_type,r.source_id,r.departure_at,
       CASE WHEN r.source_type=p_source_type AND r.source_id=p_source_id THEN 'offered' ELSE 'queued' END
  FROM public.customer_list_available_parcel_routes(
    v_booking.pickup_latitude,v_booking.pickup_longitude,
    v_booking.drop_latitude,v_booking.drop_longitude,
    (v_booking.parcel_details->>'pickup_departure_at')::timestamptz
  ) r;
  SELECT * INTO v_first FROM public.parcel_driver_requests
    WHERE parcel_booking_id=p_booking_id AND status='offered' ORDER BY candidate_order LIMIT 1;
  IF v_first.id IS NULL THEN RAISE EXCEPTION 'No eligible drivers found'; END IF;
  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_first.driver_id,'New Parcel request','A customer has requested parcel delivery on your Outstation route.',
    'parcel_booking',p_booking_id,jsonb_build_object('request_id',v_first.id,'source_type',v_first.source_type));
  RETURN jsonb_build_object('booking_id',p_booking_id,'requests_created',
    (SELECT count(*) FROM public.parcel_driver_requests WHERE parcel_booking_id=p_booking_id),
    'offered_driver_id',v_first.driver_id);
END $$;

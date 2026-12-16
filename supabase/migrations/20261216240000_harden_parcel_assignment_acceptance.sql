CREATE OR REPLACE FUNCTION public.driver_respond_parcel_request(p_request_id uuid,p_decision text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_req public.parcel_driver_requests%ROWTYPE; v_next public.parcel_driver_requests%ROWTYPE; v_booking public.parcel_bookings%ROWTYPE; v_sub public.driver_subscriptions;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF p_decision NOT IN ('accept','reject') THEN RAISE EXCEPTION 'Decision must be accept or reject'; END IF;
 SELECT * INTO v_req FROM public.parcel_driver_requests WHERE id=p_request_id AND driver_id=auth.uid() FOR UPDATE;
 IF NOT FOUND OR v_req.status<>'offered' THEN RAISE EXCEPTION 'Active Parcel request not found'; END IF;
 SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=v_req.parcel_booking_id FOR UPDATE;
 IF NOT FOUND OR v_booking.status NOT IN ('pending','quoted') THEN RAISE EXCEPTION 'Parcel is no longer awaiting a driver'; END IF;
 IF p_decision='accept' THEN
   IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved' AND online=true) THEN RAISE EXCEPTION 'Approved online driver profile required'; END IF;
   SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=auth.uid() FOR UPDATE;
   IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT(v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT(v_sub.status='active' AND v_sub.current_period_end>now())) THEN RAISE EXCEPTION 'Driver subscription expired or inactive'; END IF;
   IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_req.vehicle_id AND active=true AND verification_status='approved' AND rc_capacity_verified=true) THEN RAISE EXCEPTION 'Assigned vehicle is no longer approved and active'; END IF;
   IF v_req.source_type='personal' AND NOT EXISTS(SELECT 1 FROM public.driver_personal_outstation_routes WHERE id=v_req.source_id AND driver_id=auth.uid() AND vehicle_id=v_req.vehicle_id AND active=true AND departure_at>now()+interval '15 minutes') THEN RAISE EXCEPTION 'Personal route is no longer active'; END IF;
   IF v_req.source_type='sharing' AND NOT EXISTS(SELECT 1 FROM public.shared_taxi_trips WHERE id=v_req.source_id AND driver_id=auth.uid() AND vehicle_id=v_req.vehicle_id AND status='scheduled' AND available_seats>0 AND departure_at>now()+interval '15 minutes') THEN RAISE EXCEPTION 'Sharing trip is no longer available'; END IF;
   UPDATE public.parcel_driver_requests SET status='accepted',responded_at=now() WHERE id=v_req.id;
   UPDATE public.parcel_bookings SET assigned_driver_id=v_req.driver_id,assigned_vehicle_id=v_req.vehicle_id,
    assigned_route_type=v_req.source_type,assigned_route_id=v_req.source_id,
    shared_trip_id=CASE WHEN v_req.source_type='sharing' THEN v_req.source_id ELSE NULL END
    WHERE id=v_req.parcel_booking_id;
   UPDATE public.parcel_driver_requests SET status='skipped',responded_at=now()
    WHERE parcel_booking_id=v_req.parcel_booking_id AND id<>v_req.id AND status IN ('queued','offered');
   RETURN jsonb_build_object('ok',true,'decision','accepted','booking_id',v_req.parcel_booking_id);
 END IF;
 UPDATE public.parcel_driver_requests SET status='rejected',responded_at=now() WHERE id=v_req.id;
 SELECT * INTO v_next FROM public.parcel_driver_requests WHERE parcel_booking_id=v_req.parcel_booking_id AND status='queued' ORDER BY candidate_order LIMIT 1 FOR UPDATE;
 IF FOUND THEN
   UPDATE public.parcel_driver_requests SET status='offered' WHERE id=v_next.id;
   INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
   VALUES(v_next.driver_id,'New Parcel request','Another driver declined; this Parcel request is now offered to you.','parcel_booking',v_req.parcel_booking_id,jsonb_build_object('request_id',v_next.id,'source_type',v_next.source_type));
   RETURN jsonb_build_object('ok',true,'decision','rejected','next_driver_notified',true);
 END IF;
 UPDATE public.parcel_bookings SET assigned_driver_id=NULL,assigned_vehicle_id=NULL,assigned_route_type=NULL,assigned_route_id=NULL,shared_trip_id=NULL WHERE id=v_req.parcel_booking_id;
 RETURN jsonb_build_object('ok',true,'decision','rejected','next_driver_notified',false,'queue_exhausted',true);
END $$;

CREATE OR REPLACE FUNCTION public.admin_assign_parcel_trip(p_booking_id uuid,p_trip_id uuid)
RETURNS public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_booking public.parcel_bookings; v_trip public.shared_taxi_trips; v_sub public.driver_subscriptions;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN RAISE EXCEPTION 'Permission denied: booking_management'; END IF;
 SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
 IF v_booking.status<>'quoted' OR coalesce(v_booking.quoted_price,0)<=0 THEN RAISE EXCEPTION 'Parcel must be quoted before assigning a trip'; END IF;
 SELECT * INTO v_trip FROM public.shared_taxi_trips WHERE id=p_trip_id AND status IN ('scheduled','started');
 IF NOT FOUND OR v_trip.departure_at<now()-interval '12 hours' THEN RAISE EXCEPTION 'Eligible scheduled trip not found'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_trip.driver_id AND verification_status='approved') THEN RAISE EXCEPTION 'Assigned driver is not approved'; END IF;
 SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_trip.driver_id FOR UPDATE;
 IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT(v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT(v_sub.status='active' AND v_sub.current_period_end>now())) THEN RAISE EXCEPTION 'Driver subscription expired or inactive'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_trip.vehicle_id AND active=true AND verification_status='approved' AND rc_capacity_verified=true) THEN RAISE EXCEPTION 'Trip vehicle is not approved and active'; END IF;
 UPDATE public.parcel_bookings SET shared_trip_id=p_trip_id,assigned_driver_id=v_trip.driver_id,assigned_vehicle_id=v_trip.vehicle_id,assigned_route_type='sharing',assigned_route_id=p_trip_id,status='accepted' WHERE id=p_booking_id RETURNING * INTO v_booking;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_assign_parcel_trip','parcel_booking',p_booking_id,jsonb_build_object('trip_id',p_trip_id,'driver_id',v_trip.driver_id,'quoted_price',v_booking.quoted_price));
 RETURN v_booking;
END $$;
CREATE OR REPLACE FUNCTION public.admin_update_parcel_booking(p_booking_id uuid,p_status text,p_quoted_price numeric)
RETURNS public.parcel_bookings LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_row public.parcel_bookings; v_driver uuid; v_vehicle uuid; v_route_type text; v_route_id uuid; v_sub public.driver_subscriptions;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN RAISE EXCEPTION 'Permission denied: booking_management'; END IF;
 IF p_status NOT IN ('pending','quoted','accepted','cancelled') THEN RAISE EXCEPTION 'Pickup, transit and delivery statuses require Driver OTP verification'; END IF;
 IF p_quoted_price IS NOT NULL AND p_quoted_price<=0 THEN RAISE EXCEPTION 'Quoted price must be greater than zero'; END IF;
 SELECT * INTO v_row FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
 IF NOT (CASE v_row.status WHEN 'pending' THEN p_status IN ('quoted','cancelled') WHEN 'quoted' THEN p_status IN ('accepted','cancelled') WHEN 'accepted' THEN p_status='cancelled' ELSE false END) AND p_status<>v_row.status THEN RAISE EXCEPTION 'Invalid Admin parcel transition: % -> %',v_row.status,p_status; END IF;
 IF p_status='quoted' AND coalesce(p_quoted_price,v_row.quoted_price,0)<=0 THEN RAISE EXCEPTION 'A positive quoted price is required before setting status to quoted'; END IF;
 v_driver:=v_row.assigned_driver_id; v_vehicle:=v_row.assigned_vehicle_id; v_route_type:=v_row.assigned_route_type; v_route_id:=v_row.assigned_route_id;
 IF p_status='accepted' THEN
  IF coalesce(p_quoted_price,v_row.quoted_price,0)<=0 THEN RAISE EXCEPTION 'Parcel must have a positive quote before acceptance'; END IF;
  IF v_driver IS NULL OR v_vehicle IS NULL OR v_route_id IS NULL THEN
   IF v_row.shared_trip_id IS NULL THEN RAISE EXCEPTION 'A driver must accept the Parcel request before Admin acceptance'; END IF;
   SELECT driver_id,vehicle_id INTO v_driver,v_vehicle FROM public.shared_taxi_trips WHERE id=v_row.shared_trip_id AND status IN ('scheduled','started');
   v_route_type:='sharing'; v_route_id:=v_row.shared_trip_id;
  END IF;
  IF v_route_type='personal' AND NOT EXISTS(SELECT 1 FROM public.driver_personal_outstation_routes WHERE id=v_route_id AND driver_id=v_driver AND vehicle_id=v_vehicle AND active=true AND departure_at>=now()-interval '12 hours') THEN RAISE EXCEPTION 'Assigned Personal route is no longer active'; END IF;
  IF v_route_type='sharing' AND NOT EXISTS(SELECT 1 FROM public.shared_taxi_trips WHERE id=v_route_id AND driver_id=v_driver AND vehicle_id=v_vehicle AND status IN ('scheduled','started') AND departure_at>=now()-interval '12 hours') THEN RAISE EXCEPTION 'Assigned Sharing route is no longer active'; END IF;
  IF v_route_type NOT IN ('personal','sharing') OR v_driver IS NULL OR v_vehicle IS NULL THEN RAISE EXCEPTION 'Valid assigned driver and vehicle are required'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver AND verification_status='approved') THEN RAISE EXCEPTION 'Assigned driver is not approved'; END IF;
  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver FOR UPDATE;
  IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT(v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT(v_sub.status='active' AND v_sub.current_period_end>now())) THEN RAISE EXCEPTION 'Driver subscription expired or inactive'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_vehicle AND active=true AND verification_status='approved' AND rc_capacity_verified=true) THEN RAISE EXCEPTION 'Assigned vehicle is not approved and active'; END IF;
 END IF;
 UPDATE public.parcel_bookings SET status=p_status,
  quoted_price=CASE WHEN p_quoted_price IS NOT NULL THEN p_quoted_price ELSE quoted_price END,
  assigned_driver_id=CASE WHEN p_status='accepted' THEN v_driver ELSE assigned_driver_id END,
  assigned_vehicle_id=CASE WHEN p_status='accepted' THEN v_vehicle ELSE assigned_vehicle_id END,
  assigned_route_type=CASE WHEN p_status='accepted' THEN v_route_type ELSE assigned_route_type END,
  assigned_route_id=CASE WHEN p_status='accepted' THEN v_route_id ELSE assigned_route_id END
 WHERE id=p_booking_id RETURNING * INTO v_row;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_update_parcel_booking','parcel_booking',v_row.id,jsonb_build_object('status',v_row.status,'quoted_price',v_row.quoted_price,'assigned_driver_id',v_row.assigned_driver_id,'assigned_route_type',v_row.assigned_route_type,'assigned_route_id',v_row.assigned_route_id));
 RETURN v_row;
END $$;
-- Parcel assignment requires the assigned Driver's current subscription.
-- Admin cannot bypass Driver pickup/transit/delivery OTP state transitions.
CREATE OR REPLACE FUNCTION public.admin_update_parcel_booking(
  p_booking_id uuid, p_status text, p_quoted_price numeric
)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_row public.parcel_bookings; v_trip public.shared_taxi_trips; v_sub public.driver_subscriptions; v_allowed boolean:=false;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN RAISE EXCEPTION 'Permission denied: booking_management'; END IF;
  IF p_status NOT IN ('pending','quoted','accepted','cancelled') THEN RAISE EXCEPTION 'Pickup, transit and delivery statuses require Driver OTP verification'; END IF;
  IF p_quoted_price IS NOT NULL AND p_quoted_price<=0 THEN RAISE EXCEPTION 'Quoted price must be greater than zero'; END IF;
  SELECT * INTO v_row FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  v_allowed:=CASE v_row.status WHEN 'pending' THEN p_status IN ('quoted','cancelled') WHEN 'quoted' THEN p_status IN ('accepted','cancelled') WHEN 'accepted' THEN p_status='cancelled' ELSE false END;
  IF p_status=v_row.status THEN v_allowed:=true; END IF;
  IF NOT v_allowed THEN RAISE EXCEPTION 'Invalid Admin parcel transition: % -> %',v_row.status,p_status; END IF;
  IF p_status='quoted' AND (p_quoted_price IS NULL OR p_quoted_price<=0) THEN RAISE EXCEPTION 'A positive quoted price is required before setting status to quoted'; END IF;
  IF p_status='accepted' THEN
    IF coalesce(p_quoted_price,v_row.quoted_price) IS NULL THEN RAISE EXCEPTION 'Parcel must have a quote before it can be accepted'; END IF;
    IF v_row.shared_trip_id IS NULL THEN RAISE EXCEPTION 'Customer must select an eligible Sharing Trip before acceptance'; END IF;
    SELECT * INTO v_trip FROM public.shared_taxi_trips WHERE id=v_row.shared_trip_id AND status IN ('scheduled','started');
    IF NOT FOUND THEN RAISE EXCEPTION 'Selected Sharing Trip is no longer active'; END IF;
    IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_trip.driver_id AND verification_status='approved') THEN RAISE EXCEPTION 'Assigned driver is not approved'; END IF;
    SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_trip.driver_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Driver subscription record missing'; END IF;
    IF v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT (v_sub.status='active' AND v_sub.current_period_end>now()) THEN RAISE EXCEPTION 'Driver subscription expired or inactive; new Parcel assignments are blocked'; END IF;
    IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_trip.vehicle_id AND active=true AND verification_status='approved') THEN RAISE EXCEPTION 'Assigned vehicle is not approved and active'; END IF;
  END IF;
  UPDATE public.parcel_bookings SET status=p_status,quoted_price=CASE WHEN p_quoted_price IS NOT NULL THEN p_quoted_price ELSE quoted_price END WHERE id=p_booking_id RETURNING * INTO v_row;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_update_parcel_booking','parcel_booking',v_row.id,jsonb_build_object('status',v_row.status,'quoted_price',v_row.quoted_price));
  RETURN v_row;
END;
$$;

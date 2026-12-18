-- Add explicit route assignment metadata. Legacy shared_trip_id rows remain valid.
ALTER TABLE public.parcel_bookings
  ADD COLUMN IF NOT EXISTS assigned_route_type text,
  ADD COLUMN IF NOT EXISTS assigned_route_id uuid,
  ADD COLUMN IF NOT EXISTS assigned_driver_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS assigned_vehicle_id uuid REFERENCES public.vehicles(id) ON DELETE SET NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname='parcel_bookings_assigned_route_type_check'
      AND conrelid='public.parcel_bookings'::regclass
  ) THEN
    ALTER TABLE public.parcel_bookings
      ADD CONSTRAINT parcel_bookings_assigned_route_type_check
      CHECK (assigned_route_type IS NULL OR assigned_route_type IN ('personal','sharing'));
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS parcel_bookings_assigned_route_driver_status_idx
  ON public.parcel_bookings (assigned_driver_id, status)
  WHERE assigned_route_id IS NOT NULL;

-- Driver parcel worklist and transit transition support both Personal and Sharing routes.
-- Legacy shared_trip_id rows remain supported for existing bookings.
CREATE OR REPLACE FUNCTION public.driver_list_trip_parcels()
RETURNS SETOF public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_driver uuid:=auth.uid();
BEGIN
  IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=v_driver AND dp.verification_status='approved'
  ) THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;

  -- New Personal route assignments.
  RETURN QUERY
  SELECT pb.* FROM public.parcel_bookings pb
  JOIN public.driver_personal_outstation_routes pr
    ON pr.id=pb.assigned_route_id
  JOIN public.vehicles v
    ON v.id=coalesce(pb.assigned_vehicle_id,pr.vehicle_id)
  WHERE pb.assigned_route_type='personal'
    AND coalesce(pb.assigned_driver_id,pr.driver_id)=v_driver
    AND (pb.assigned_vehicle_id IS NULL OR pb.assigned_vehicle_id=pr.vehicle_id)
    AND pr.driver_id=v_driver AND pr.active=true
    AND pr.departure_at>=now()-interval '12 hours'
    AND v.active=true AND v.verification_status='approved'
    AND pb.status IN ('accepted','picked_up','in_transit');

  -- New Sharing route assignments and legacy shared_trip_id assignments.
  RETURN QUERY
  SELECT pb.* FROM public.parcel_bookings pb
  JOIN public.shared_taxi_trips st
    ON st.id=CASE
      WHEN pb.assigned_route_type='sharing' THEN pb.assigned_route_id
      WHEN pb.assigned_route_type IS NULL THEN pb.shared_trip_id
      ELSE NULL
    END
  JOIN public.vehicles v
    ON v.id=coalesce(pb.assigned_vehicle_id,st.vehicle_id)
  WHERE coalesce(pb.assigned_driver_id,st.driver_id)=v_driver
    AND (pb.assigned_vehicle_id IS NULL OR pb.assigned_vehicle_id=st.vehicle_id)
    AND st.driver_id=v_driver
    AND st.status IN ('scheduled','started','active','published')
    AND st.departure_at>=now()-interval '12 hours'
    AND v.active=true AND v.verification_status='approved'
    AND pb.status IN ('accepted','picked_up','in_transit')
  ORDER BY pb.created_at;
END; $$;
REVOKE ALL ON FUNCTION public.driver_list_trip_parcels() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_trip_parcels() TO authenticated;

CREATE OR REPLACE FUNCTION public.driver_set_parcel_in_transit(p_booking_id uuid)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE
  v_driver uuid:=auth.uid();
  v_row public.parcel_bookings%ROWTYPE;
  v_route_driver uuid;
  v_route_vehicle uuid;
BEGIN
  IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT * INTO v_row FROM public.parcel_bookings
   WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Assigned parcel not found'; END IF;

  -- Resolve and validate the actual route first. Assignment columns must never
  -- substitute for a missing, inactive, or differently-owned route.
  IF v_row.assigned_route_type='personal' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.driver_personal_outstation_routes
     WHERE id=v_row.assigned_route_id AND active=true
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.assigned_route_type='sharing' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.assigned_route_id
       AND status IN ('scheduled','started','active','published')
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.assigned_route_type IS NULL AND v_row.shared_trip_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.shared_trip_id
       AND status IN ('scheduled','started','active','published')
       AND departure_at>=now()-interval '12 hours';
  ELSE
    RAISE EXCEPTION 'Active assigned Personal or Sharing route required';
  END IF;

  IF v_route_driver IS NULL OR v_route_vehicle IS NULL THEN
    RAISE EXCEPTION 'Active assigned parcel route not found';
  END IF;
  IF v_route_driver IS DISTINCT FROM v_driver
     OR (v_row.assigned_driver_id IS NOT NULL
         AND v_row.assigned_driver_id IS DISTINCT FROM v_route_driver) THEN
    RAISE EXCEPTION 'Only the assigned route driver can update this parcel';
  END IF;
  IF v_row.assigned_vehicle_id IS NOT NULL
     AND v_row.assigned_vehicle_id IS DISTINCT FROM v_route_vehicle THEN
    RAISE EXCEPTION 'Assigned vehicle does not match the route vehicle';
  END IF;

  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles
    WHERE user_id=v_driver AND verification_status='approved')
     OR NOT EXISTS(SELECT 1 FROM public.vehicles
       WHERE id=v_route_vehicle AND active=true AND verification_status='approved') THEN
    RAISE EXCEPTION 'Approved active Driver and route vehicle required';
  END IF;
  IF v_row.status<>'picked_up' THEN
    RAISE EXCEPTION 'Parcel must be picked up before transit';
  END IF;
  UPDATE public.parcel_bookings SET status='in_transit'
   WHERE id=p_booking_id RETURNING * INTO v_row;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
   VALUES(v_driver,'driver_parcel_in_transit','parcel_booking',p_booking_id,
     jsonb_build_object('status','in_transit','route_type',v_row.assigned_route_type));
  RETURN v_row;
END; $$;
REVOKE ALL ON FUNCTION public.driver_set_parcel_in_transit(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_set_parcel_in_transit(uuid) TO authenticated;


-- Keep the existing Admin Sharing assignment flow, but persist the explicit
-- route metadata used by the Driver worklist and OTP authorization.
CREATE OR REPLACE FUNCTION public.admin_assign_parcel_trip(p_booking_id uuid,p_trip_id uuid)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE v_booking public.parcel_bookings; v_trip public.shared_taxi_trips;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management';
  END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  IF v_booking.status <> 'quoted' OR coalesce(v_booking.quoted_price,0) <= 0 THEN
    RAISE EXCEPTION 'Parcel must be quoted before assigning a trip';
  END IF;
  SELECT * INTO v_trip FROM public.shared_taxi_trips WHERE id=p_trip_id;
  IF NOT FOUND OR v_trip.status NOT IN ('scheduled','started') THEN
    RAISE EXCEPTION 'Eligible scheduled trip not found';
  END IF;
  IF v_trip.departure_at < now() - interval '12 hours' THEN
    RAISE EXCEPTION 'Trip departure window has expired';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_trip.driver_id AND verification_status='approved') THEN
    RAISE EXCEPTION 'Assigned driver is not approved';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles WHERE id=v_trip.vehicle_id AND active=true AND verification_status='approved') THEN
    RAISE EXCEPTION 'Trip vehicle is not approved and active';
  END IF;
  UPDATE public.parcel_bookings
     SET shared_trip_id=p_trip_id, assigned_route_type='sharing',
         assigned_route_id=p_trip_id, assigned_driver_id=v_trip.driver_id,
         assigned_vehicle_id=v_trip.vehicle_id, status='accepted'
   WHERE id=p_booking_id RETURNING * INTO v_booking;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'admin_assign_parcel_trip','parcel_booking',p_booking_id,
    jsonb_build_object('trip_id',p_trip_id,'driver_id',v_trip.driver_id,
                       'vehicle_id',v_trip.vehicle_id,'quoted_price',v_booking.quoted_price));
  RETURN v_booking;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_assign_parcel_personal_route(p_booking_id uuid,p_route_id uuid)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE
  v_booking public.parcel_bookings;
  v_route public.driver_personal_outstation_routes;
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Permission denied: booking_management';
  END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Parcel booking not found'; END IF;
  IF v_booking.status <> 'quoted' OR coalesce(v_booking.quoted_price,0) <= 0 THEN
    RAISE EXCEPTION 'Parcel must be quoted before assigning a route';
  END IF;
  SELECT * INTO v_route FROM public.driver_personal_outstation_routes
   WHERE id=p_route_id AND active=true
     AND departure_at>=now()-interval '12 hours';
  IF NOT FOUND THEN RAISE EXCEPTION 'Eligible active Personal route not found'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles
    WHERE user_id=v_route.driver_id AND verification_status='approved') THEN
    RAISE EXCEPTION 'Assigned driver is not approved';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles
    WHERE id=v_route.vehicle_id AND active=true AND verification_status='approved') THEN
    RAISE EXCEPTION 'Personal route vehicle is not approved and active';
  END IF;
  UPDATE public.parcel_bookings
     SET shared_trip_id=NULL, assigned_route_type='personal',
         assigned_route_id=p_route_id, assigned_driver_id=v_route.driver_id,
         assigned_vehicle_id=v_route.vehicle_id, status='accepted'
   WHERE id=p_booking_id RETURNING * INTO v_booking;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'admin_assign_parcel_personal_route','parcel_booking',p_booking_id,
    jsonb_build_object('route_id',p_route_id,'driver_id',v_route.driver_id,
                       'vehicle_id',v_route.vehicle_id,'quoted_price',v_booking.quoted_price));
  RETURN v_booking;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_assign_parcel_trip(uuid,uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_assign_parcel_personal_route(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_assign_parcel_trip(uuid,uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.admin_assign_parcel_personal_route(uuid,uuid) TO authenticated,service_role;


-- Revalidate the same Personal/Sharing route and approved vehicle for both
-- Pickup and Delivery OTP verification, including the delivery proof objects.
CREATE OR REPLACE FUNCTION public.driver_verify_parcel_otp(
  p_booking_id uuid,
  p_challenge_type text,
  p_otp_hash text,
  p_delivery_proof_path text DEFAULT NULL,
  p_signature_path text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,private,pg_temp AS $$
DECLARE
  v_driver uuid:=auth.uid();
  v_ch public.parcel_otp_challenges%ROWTYPE;
  v_row public.parcel_bookings%ROWTYPE;
  v_route_driver uuid;
  v_route_vehicle uuid;
BEGIN
  IF v_driver IS NULL THEN
    RETURN jsonb_build_object('ok',false,'code','login_required');
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles
    WHERE user_id=v_driver AND verification_status='approved') THEN
    RETURN jsonb_build_object('ok',false,'code','driver_not_approved');
  END IF;
  IF p_challenge_type NOT IN ('pickup','delivery')
     OR p_otp_hash IS NULL OR length(p_otp_hash)<>64 THEN
    RETURN jsonb_build_object('ok',false,'code','invalid_request');
  END IF;

  SELECT * INTO v_row FROM public.parcel_bookings
   WHERE id=p_booking_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok',false,'code','assigned_parcel_not_found');
  END IF;

  IF v_row.assigned_route_type='personal' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.driver_personal_outstation_routes
     WHERE id=v_row.assigned_route_id AND active=true
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.assigned_route_type='sharing' AND v_row.assigned_route_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.assigned_route_id
       AND status IN ('scheduled','started','active','published')
       AND departure_at>=now()-interval '12 hours';
  ELSIF v_row.assigned_route_type IS NULL AND v_row.shared_trip_id IS NOT NULL THEN
    SELECT driver_id,vehicle_id INTO v_route_driver,v_route_vehicle
      FROM public.shared_taxi_trips
     WHERE id=v_row.shared_trip_id
       AND status IN ('scheduled','started','active','published')
       AND departure_at>=now()-interval '12 hours';
  ELSE
    RETURN jsonb_build_object('ok',false,'code','assigned_active_parcel_route_not_found');
  END IF;

  IF v_route_driver IS NULL OR v_route_vehicle IS NULL
     OR v_route_driver IS DISTINCT FROM v_driver
     OR (v_row.assigned_driver_id IS NOT NULL
         AND v_row.assigned_driver_id IS DISTINCT FROM v_route_driver)
     OR (v_row.assigned_vehicle_id IS NOT NULL
         AND v_row.assigned_vehicle_id IS DISTINCT FROM v_route_vehicle)
     OR NOT EXISTS(SELECT 1 FROM public.vehicles
       WHERE id=v_route_vehicle AND active=true AND verification_status='approved') THEN
    RETURN jsonb_build_object('ok',false,'code','assigned_active_parcel_route_not_found');
  END IF;

  IF (p_challenge_type='pickup' AND v_row.status<>'accepted')
     OR (p_challenge_type='delivery' AND v_row.status<>'in_transit') THEN
    RETURN jsonb_build_object('ok',false,'code','invalid_parcel_status');
  END IF;

  SELECT * INTO v_ch FROM public.parcel_otp_challenges
   WHERE parcel_booking_id=p_booking_id AND challenge_type=p_challenge_type
   FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok',false,'code','otp_not_found');
  END IF;
  IF v_ch.driver_id IS DISTINCT FROM v_driver THEN
    RETURN jsonb_build_object('ok',false,'code','forbidden');
  END IF;
  IF v_ch.verified_at IS NOT NULL THEN
    RETURN jsonb_build_object('ok',false,'code','otp_already_used');
  END IF;
  IF v_ch.expires_at<=now() THEN
    RETURN jsonb_build_object('ok',false,'code','otp_expired');
  END IF;
  IF v_ch.attempts>=5 THEN
    RETURN jsonb_build_object('ok',false,'code','attempt_limit');
  END IF;
  IF v_ch.otp_hash<>p_otp_hash THEN
    UPDATE public.parcel_otp_challenges SET attempts=attempts+1 WHERE id=v_ch.id;
    RETURN jsonb_build_object('ok',false,'code','incorrect_otp',
      'attempts_remaining',greatest(0,4-v_ch.attempts));
  END IF;

  IF p_challenge_type='pickup' THEN
    UPDATE public.parcel_bookings SET status='picked_up'
     WHERE id=p_booking_id;
  ELSE
    IF coalesce(trim(p_delivery_proof_path),'')=''
       OR coalesce(trim(p_signature_path),'')='' THEN
      RETURN jsonb_build_object('ok',false,'code','delivery_proof_required');
    END IF;
    IF split_part(p_delivery_proof_path,'/',1)<>v_driver::text
       OR split_part(p_signature_path,'/',1)<>v_driver::text
       OR NOT EXISTS(SELECT 1 FROM storage.objects
         WHERE bucket_id='parcel-private' AND name=p_delivery_proof_path)
       OR NOT EXISTS(SELECT 1 FROM storage.objects
         WHERE bucket_id='parcel-private' AND name=p_signature_path) THEN
      RETURN jsonb_build_object('ok',false,'code','invalid_delivery_proof');
    END IF;
    UPDATE public.parcel_bookings
       SET status='delivered',delivered_at=now(),
           delivery_proof_path=p_delivery_proof_path,
           delivery_signature_path=p_signature_path
     WHERE id=p_booking_id;
  END IF;

  UPDATE public.parcel_otp_challenges
     SET verified_at=now()
   WHERE id=v_ch.id AND verified_at IS NULL;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver,'parcel_'||p_challenge_type||'_otp_verified',
    'parcel_booking',p_booking_id,
    jsonb_build_object('delivery_proof_path',p_delivery_proof_path,
                       'signature_path',p_signature_path,
                       'route_type',v_row.assigned_route_type));
  RETURN jsonb_build_object('ok',true,
    'parcel_status',CASE WHEN p_challenge_type='pickup' THEN 'picked_up' ELSE 'delivered' END);
END;
$$;
REVOKE ALL ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) TO authenticated,service_role;

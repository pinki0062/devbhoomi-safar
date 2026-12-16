CREATE OR REPLACE FUNCTION public.driver_list_trip_parcels()
RETURNS SETOF public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_driver uuid:=auth.uid();
BEGIN
 IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver AND verification_status='approved') THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;
 RETURN QUERY
 SELECT pb.* FROM public.parcel_bookings pb
 JOIN public.vehicles v ON v.id=pb.assigned_vehicle_id AND v.active=true AND v.verification_status='approved'
 WHERE pb.assigned_driver_id=v_driver
 AND pb.assigned_route_type IN ('personal','sharing')
 AND pb.status IN ('accepted','picked_up','in_transit')
 AND ((pb.assigned_route_type='personal' AND EXISTS(
   SELECT 1 FROM public.driver_personal_outstation_routes r
   WHERE r.id=pb.assigned_route_id AND r.driver_id=v_driver AND r.vehicle_id=v.id AND r.active=true AND r.departure_at>=now()-interval '12 hours'))
 OR (pb.assigned_route_type='sharing' AND EXISTS(
   SELECT 1 FROM public.shared_taxi_trips t
   WHERE t.id=pb.assigned_route_id AND t.driver_id=v_driver AND t.vehicle_id=v.id AND t.status IN ('scheduled','started') AND t.departure_at>=now()-interval '12 hours')))
 ORDER BY pb.created_at;
END $$;

CREATE OR REPLACE FUNCTION public.driver_set_parcel_in_transit(p_booking_id uuid)
RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_driver uuid:=auth.uid(); v_row public.parcel_bookings;
BEGIN
 IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver AND verification_status='approved') THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;
 SELECT pb.* INTO v_row FROM public.parcel_bookings pb
 JOIN public.vehicles v ON v.id=pb.assigned_vehicle_id AND v.active=true AND v.verification_status='approved'
 WHERE pb.id=p_booking_id AND pb.assigned_driver_id=v_driver
 AND ((pb.assigned_route_type='personal' AND EXISTS(SELECT 1 FROM public.driver_personal_outstation_routes r WHERE r.id=pb.assigned_route_id AND r.driver_id=v_driver AND r.active=true AND r.departure_at>=now()-interval '12 hours'))
 OR (pb.assigned_route_type='sharing' AND EXISTS(SELECT 1 FROM public.shared_taxi_trips t WHERE t.id=pb.assigned_route_id AND t.driver_id=v_driver AND t.status IN ('scheduled','started') AND t.departure_at>=now()-interval '12 hours')))
 FOR UPDATE OF pb;
 IF NOT FOUND THEN RAISE EXCEPTION 'Assigned active parcel route not found'; END IF;
 IF v_row.status<>'picked_up' THEN RAISE EXCEPTION 'Parcel must be picked up before transit'; END IF;
 UPDATE public.parcel_bookings SET status='in_transit' WHERE id=p_booking_id RETURNING * INTO v_row;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(v_driver,'driver_parcel_in_transit','parcel_booking',p_booking_id,jsonb_build_object('status','in_transit','route_type',v_row.assigned_route_type));
 RETURN v_row;
END $$;

CREATE OR REPLACE FUNCTION public.driver_verify_parcel_otp(
 p_booking_id uuid,p_challenge_type text,p_otp_hash text,
 p_delivery_proof_path text DEFAULT NULL,p_signature_path text DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_driver uuid:=auth.uid(); v_ch public.parcel_otp_challenges%ROWTYPE; v_row public.parcel_bookings%ROWTYPE;
BEGIN
 IF v_driver IS NULL THEN RETURN jsonb_build_object('ok',false,'code','login_required'); END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_driver AND verification_status='approved') THEN RETURN jsonb_build_object('ok',false,'code','driver_not_approved'); END IF;
 IF p_challenge_type NOT IN ('pickup','delivery') OR p_otp_hash IS NULL OR length(p_otp_hash)<>64 THEN RETURN jsonb_build_object('ok',false,'code','invalid_request'); END IF;
 SELECT * INTO v_ch FROM public.parcel_otp_challenges WHERE parcel_booking_id=p_booking_id AND challenge_type=p_challenge_type FOR UPDATE;
 IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','otp_not_found'); END IF;
 IF v_ch.driver_id<>v_driver THEN RETURN jsonb_build_object('ok',false,'code','forbidden'); END IF;
 IF v_ch.verified_at IS NOT NULL THEN RETURN jsonb_build_object('ok',false,'code','otp_already_used'); END IF;
 IF v_ch.expires_at<=now() THEN RETURN jsonb_build_object('ok',false,'code','otp_expired'); END IF;
 IF v_ch.attempts>=5 THEN RETURN jsonb_build_object('ok',false,'code','attempt_limit'); END IF;
 IF v_ch.otp_hash<>p_otp_hash THEN
   UPDATE public.parcel_otp_challenges SET attempts=attempts+1 WHERE id=v_ch.id;
   RETURN jsonb_build_object('ok',false,'code','incorrect_otp','attempts_remaining',greatest(0,4-v_ch.attempts));
 END IF;
 SELECT pb.* INTO v_row FROM public.parcel_bookings pb
 JOIN public.vehicles v ON v.id=pb.assigned_vehicle_id AND v.active=true AND v.verification_status='approved'
 WHERE pb.id=p_booking_id AND pb.assigned_driver_id=v_driver
 AND ((pb.assigned_route_type='personal' AND EXISTS(SELECT 1 FROM public.driver_personal_outstation_routes r WHERE r.id=pb.assigned_route_id AND r.driver_id=v_driver AND r.active=true AND r.departure_at>=now()-interval '12 hours'))
 OR (pb.assigned_route_type='sharing' AND EXISTS(SELECT 1 FROM public.shared_taxi_trips t WHERE t.id=pb.assigned_route_id AND t.driver_id=v_driver AND t.status IN ('scheduled','started') AND t.departure_at>=now()-interval '12 hours')))
 FOR UPDATE OF pb;
 IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'code','assigned_active_parcel_route_not_found'); END IF;
 IF p_challenge_type='pickup' AND v_row.status='accepted' THEN
   UPDATE public.parcel_bookings SET status='picked_up' WHERE id=p_booking_id;
 ELSIF p_challenge_type='delivery' AND v_row.status='in_transit' THEN
   IF coalesce(trim(p_delivery_proof_path),'')='' OR coalesce(trim(p_signature_path),'')='' THEN RETURN jsonb_build_object('ok',false,'code','delivery_proof_required'); END IF;
   IF split_part(p_delivery_proof_path,'/',1)<>v_driver::text OR split_part(p_signature_path,'/',1)<>v_driver::text
    OR NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='parcel-private' AND name=p_delivery_proof_path)
    OR NOT EXISTS(SELECT 1 FROM storage.objects WHERE bucket_id='parcel-private' AND name=p_signature_path) THEN RETURN jsonb_build_object('ok',false,'code','invalid_delivery_proof'); END IF;
   UPDATE public.parcel_bookings SET status='delivered',delivered_at=now(),delivery_proof_path=p_delivery_proof_path,delivery_signature_path=p_signature_path WHERE id=p_booking_id;
 ELSE RETURN jsonb_build_object('ok',false,'code','invalid_parcel_status'); END IF;
 UPDATE public.parcel_otp_challenges SET verified_at=now() WHERE id=v_ch.id AND verified_at IS NULL;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(v_driver,'parcel_'||p_challenge_type||'_otp_verified','parcel_booking',p_booking_id,
 jsonb_build_object('delivery_proof_path',p_delivery_proof_path,'signature_path',p_signature_path,'route_type',v_row.assigned_route_type));
 RETURN jsonb_build_object('ok',true,'parcel_status',CASE WHEN p_challenge_type='pickup' THEN 'picked_up' ELSE 'delivered' END);
END $$;

REVOKE ALL ON FUNCTION public.driver_list_trip_parcels() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.driver_set_parcel_in_transit(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_list_trip_parcels() TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.driver_set_parcel_in_transit(uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.driver_verify_parcel_otp(uuid,text,text,text,text) TO authenticated,service_role;

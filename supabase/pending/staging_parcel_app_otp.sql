-- Pickup/delivery OTP is visible only to the signed-in, phone-verified sender/receiver.
-- No SMS provider or driver-visible code. Existing atomic driver verification preserved.
CREATE OR REPLACE FUNCTION public.list_my_parcel_handover_codes()
RETURNS TABLE(booking_id uuid,pickup text,drop_location text,status text,challenge_type text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
SELECT pb.id,pb.pickup,pb.drop_location,pb.status,CASE WHEN pb.status='accepted' THEN 'pickup' ELSE 'delivery' END
FROM public.parcel_bookings pb
JOIN auth.users u ON u.id=auth.uid() AND u.phone_confirmed_at IS NOT NULL
WHERE pb.status IN ('accepted','in_transit') AND pb.assigned_driver_id IS DISTINCT FROM auth.uid()
AND regexp_replace(coalesce(u.phone,''),'[^0-9]','','g') ~ '^(91)?[6-9][0-9]{9}$'
AND regexp_replace(CASE WHEN pb.status='accepted' THEN coalesce(pb.parcel_details->>'sender_phone',pb.parcel_details->>'sender_mobile','') ELSE coalesce(pb.parcel_details->>'receiver_phone',pb.parcel_details->>'receiver_mobile','') END,'[^0-9]','','g') ~ '^(91)?[6-9][0-9]{9}$'
AND right(regexp_replace(coalesce(u.phone,''),'[^0-9]','','g'),10)=right(regexp_replace(CASE WHEN pb.status='accepted' THEN coalesce(pb.parcel_details->>'sender_phone',pb.parcel_details->>'sender_mobile','') ELSE coalesce(pb.parcel_details->>'receiver_phone',pb.parcel_details->>'receiver_mobile','') END,'[^0-9]','','g'),10)
ORDER BY pb.created_at DESC LIMIT 100
$$;
CREATE OR REPLACE FUNCTION public.service_generate_parcel_handover_otp(p_booking_id uuid,p_challenge_type text,p_user_id uuid,p_otp_hash text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE b public.parcel_bookings%ROWTYPE; mobile text; verified_phone text; saved uuid; ts timestamptz:=clock_timestamp();
BEGIN
 IF p_user_id IS NULL OR p_challenge_type NOT IN ('pickup','delivery') OR p_otp_hash IS NULL OR p_otp_hash !~ '^[0-9a-f]{64}$' THEN RETURN 'invalid_request'; END IF;
 SELECT regexp_replace(coalesce(phone,''),'[^0-9]','','g') INTO verified_phone FROM auth.users WHERE id=p_user_id AND phone_confirmed_at IS NOT NULL;
 IF verified_phone IS NULL OR verified_phone !~ '^(91)?[6-9][0-9]{9}$' THEN RETURN 'forbidden'; END IF;
 SELECT * INTO b FROM public.parcel_bookings WHERE id=p_booking_id;
 IF NOT FOUND THEN RETURN 'forbidden'; END IF;
 mobile:=regexp_replace(CASE WHEN p_challenge_type='pickup' THEN coalesce(b.parcel_details->>'sender_phone',b.parcel_details->>'sender_mobile','') ELSE coalesce(b.parcel_details->>'receiver_phone',b.parcel_details->>'receiver_mobile','') END,'[^0-9]','','g');
 IF mobile !~ '^(91)?[6-9][0-9]{9}$' OR right(mobile,10)<>right(verified_phone,10) OR b.assigned_driver_id IS NULL OR b.assigned_driver_id=p_user_id THEN RETURN 'forbidden'; END IF;
 IF b.status IS DISTINCT FROM (CASE WHEN p_challenge_type='pickup' THEN 'accepted' ELSE 'in_transit' END) THEN RETURN 'invalid_status'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.vehicles v JOIN public.driver_profiles d ON d.user_id=b.assigned_driver_id WHERE v.id=b.assigned_vehicle_id AND v.active AND v.verification_status='approved' AND d.verification_status='approved') THEN RETURN 'route_unavailable'; END IF;
 IF NOT (
   (b.assigned_route_type='personal' AND EXISTS(SELECT 1 FROM public.driver_personal_outstation_routes r WHERE r.id=b.assigned_route_id AND r.driver_id=b.assigned_driver_id AND r.vehicle_id=b.assigned_vehicle_id AND r.active AND r.departure_at>=now()-interval '12 hours'))
   OR (b.assigned_route_type='sharing' AND EXISTS(SELECT 1 FROM public.shared_taxi_trips t WHERE t.id=b.assigned_route_id AND t.driver_id=b.assigned_driver_id AND t.vehicle_id=b.assigned_vehicle_id AND t.status IN ('scheduled','started') AND t.departure_at>=now()-interval '12 hours'))
 ) THEN RETURN 'route_unavailable'; END IF;
 INSERT INTO public.parcel_otp_challenges AS o(parcel_booking_id,challenge_type,driver_id,otp_hash,expires_at,attempts,last_sent_at,created_at)
 VALUES(b.id,p_challenge_type,b.assigned_driver_id,p_otp_hash,ts+interval '5 minutes',0,ts,ts)
 ON CONFLICT(parcel_booking_id,challenge_type) DO UPDATE SET driver_id=excluded.driver_id,otp_hash=excluded.otp_hash,expires_at=excluded.expires_at,attempts=0,last_sent_at=excluded.last_sent_at,created_at=excluded.created_at
 WHERE o.verified_at IS NULL AND o.last_sent_at<=ts-interval '60 seconds'
 RETURNING id INTO saved;
 IF saved IS NULL THEN RETURN 'cooldown_or_used'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(p_user_id,'parcel_'||p_challenge_type||'_otp_generated','parcel_booking',p_booking_id,'{}'::jsonb);
 RETURN 'generated';
END $$;
REVOKE ALL ON FUNCTION public.list_my_parcel_handover_codes() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.list_my_parcel_handover_codes() TO authenticated;
REVOKE ALL ON FUNCTION public.service_generate_parcel_handover_otp(uuid,text,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.service_generate_parcel_handover_otp(uuid,text,uuid,text) TO service_role;

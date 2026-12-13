-- A missing subscription row must not bypass the Driver ride-accept guard.
CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $function$
DECLARE
 v_driver_id uuid:=auth.uid(); v_category text; v_pickup text; v_pickup_locality text; v_pickup_district text;
 v_scheduled_at timestamptz; v_vehicle_id uuid; v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
 IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0 AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)) THEN
  RAISE EXCEPTION 'Approved online driver with saved and authorized service areas is required';
 END IF;
 SELECT b.vehicle_category,b.pickup,b.fare_snapshot->>'pickup_locality',b.fare_snapshot->>'district',b.scheduled_at
 INTO v_category,v_pickup,v_pickup_locality,v_pickup_district,v_scheduled_at
 FROM public.bookings b WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
 IF v_scheduled_at<now()-interval '5 minutes' THEN RAISE EXCEPTION 'This ride has expired and can no longer be accepted'; END IF;
 SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Subscription record missing. Admin must activate the Driver trial or Driver must purchase a plan.'; END IF;
 IF v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT (v_sub.status='active' AND v_sub.current_period_end>now()) THEN
  RAISE EXCEPTION 'Subscription expired or inactive. Renew to accept new rides.';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id) JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true WHERE dp.user_id=v_driver_id AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR assigned.area_id=ANY(dp.admin_service_areas)) AND lower(COALESCE(v_pickup_locality,''))=lower(sa.locality) AND (NULLIF(v_pickup_district,'') IS NULL OR lower(v_pickup_district)=lower(sa.district))) THEN RAISE EXCEPTION 'यह बुकिंग आपके चुने हुए जिले और Service Area में नहीं है।'; END IF;
 SELECT v.id INTO v_vehicle_id FROM public.vehicles v WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved' AND (v_category IS NULL OR lower(v.category)=lower(v_category)) ORDER BY v.created_at ASC LIMIT 1;
 IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted' WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(p_booking_id,v_driver_id,'accepted',jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true,'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
 RETURN true;
END; $function$;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;

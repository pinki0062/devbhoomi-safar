-- v115: Drivers must explicitly select active service areas before going online.
-- Admin allocations are hard limits; driver's saved selection is the effective coverage.

CREATE OR REPLACE FUNCTION public.driver_set_online(p_online boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_user uuid := auth.uid();
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles
    WHERE user_id=v_user AND verification_status='approved'
  ) THEN RAISE EXCEPTION 'Driver approval is required before going online'; END IF;

  IF COALESCE(p_online,false) THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.vehicles
      WHERE driver_id=v_user AND active=true AND verification_status='approved'
    ) THEN RAISE EXCEPTION 'At least one active approved vehicle is required'; END IF;

    IF NOT EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      WHERE dp.user_id=v_user AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])) > 0
    ) THEN RAISE EXCEPTION 'Online होने से पहले अपने Service Areas चुनकर Save करें।'; END IF;

    IF EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) x(area_id)
      LEFT JOIN public.service_areas sa ON sa.id=x.area_id AND sa.active=true
      WHERE dp.user_id=v_user AND sa.id IS NULL
    ) THEN RAISE EXCEPTION 'आपके चुने हुए Service Areas में कोई inactive या unavailable है। सूची Refresh करके दोबारा Save करें।'; END IF;

    IF EXISTS (
      SELECT 1 FROM public.driver_profiles dp
      WHERE dp.user_id=v_user
        AND cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[])) > 0
        AND NOT (COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
    ) THEN RAISE EXCEPTION 'आपके चुने हुए Service Areas Admin की निर्धारित सीमा से बाहर हैं।'; END IF;
  END IF;

  UPDATE public.driver_profiles SET online=COALESCE(p_online,false) WHERE user_id=v_user;
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_list_open_taxi_bookings()
RETURNS SETOF public.bookings
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=auth.uid() AND dp.verification_status='approved' AND dp.online=true
      AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])) > 0
      AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
        OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
  ) THEN
    RAISE EXCEPTION 'केवल Approved और Online Driver अपने Save किए हुए Service Areas में Ride देख सकते हैं।';
  END IF;

  RETURN QUERY
  SELECT b.*
  FROM public.bookings b
  WHERE b.status='pending' AND b.driver_id IS NULL
    AND b.scheduled_at >= now() - interval '5 minutes'
    AND EXISTS (
      SELECT 1 FROM public.vehicles v
      WHERE v.driver_id=auth.uid() AND v.active=true AND v.verification_status='approved'
        AND (b.vehicle_category IS NULL OR lower(v.category)=lower(b.vehicle_category))
    )
    AND EXISTS (
      SELECT 1
      FROM public.driver_profiles dp
      CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id)
      JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
      WHERE dp.user_id=auth.uid()
        AND (COALESCE(dp.admin_service_areas,ARRAY[]::uuid[])=ARRAY[]::uuid[]
          OR assigned.area_id=ANY(dp.admin_service_areas))
        AND lower(COALESCE(b.fare_snapshot->>'pickup_locality',''))=lower(sa.locality)
        AND (NULLIF(b.fare_snapshot->>'district','') IS NULL
          OR lower(b.fare_snapshot->>'district')=lower(sa.district))
    )
  ORDER BY b.scheduled_at ASC
  LIMIT 100;
END;
$function$;

CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_driver_id uuid := auth.uid();
  v_category text;
  v_pickup text;
  v_pickup_locality text;
  v_pickup_district text;
  v_scheduled_at timestamptz;
  v_vehicle_id uuid;
BEGIN
  IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles dp
    WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true
      AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[])) > 0
      AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
        OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
  ) THEN RAISE EXCEPTION 'Approved online driver with saved and authorized service areas is required'; END IF;

  SELECT b.vehicle_category,b.pickup,b.fare_snapshot->>'pickup_locality',
         b.fare_snapshot->>'district',b.scheduled_at
  INTO v_category,v_pickup,v_pickup_locality,v_pickup_district,v_scheduled_at
  FROM public.bookings b
  WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
  IF v_scheduled_at < now() - interval '5 minutes' THEN
    RAISE EXCEPTION 'This ride has expired and can no longer be accepted';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.driver_profiles dp
    CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id)
    JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true
    WHERE dp.user_id=v_driver_id
      AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
        OR assigned.area_id=ANY(dp.admin_service_areas))
      AND lower(COALESCE(v_pickup_locality,''))=lower(sa.locality)
      AND (NULLIF(v_pickup_district,'') IS NULL OR lower(v_pickup_district)=lower(sa.district))
  ) THEN RAISE EXCEPTION 'यह बुकिंग आपके चुने हुए जिले और Service Area में नहीं है।'; END IF;

  SELECT v.id INTO v_vehicle_id
  FROM public.vehicles v
  WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved'
    AND (v_category IS NULL OR lower(v.category)=lower(v_category))
  ORDER BY v.created_at ASC LIMIT 1;
  IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;

  UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
  WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;

  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
  VALUES(p_booking_id,v_driver_id,'accepted',jsonb_build_object(
    'vehicle_id',v_vehicle_id,'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,
    jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true,
      'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_driver_status(p_driver_id uuid,p_status text,p_review_note text DEFAULT NULL)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
 v_old_status text;
 v_missing text[]:=ARRAY[]::text[];
 v_doc_type text;
 v_doc_status text;
 v_note text:=NULLIF(trim(p_review_note),'');
 v_title text;
 v_body text;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('driver_verification') THEN RAISE EXCEPTION 'Driver verification permission required'; END IF;
 IF p_driver_id IS NULL OR p_status NOT IN ('approved','rejected','suspended') THEN RAISE EXCEPTION 'Invalid driver or status'; END IF;
 IF p_status='rejected' AND v_note IS NULL THEN RAISE EXCEPTION 'Driver rejection reason is required'; END IF;
 SELECT verification_status INTO v_old_status FROM public.driver_profiles WHERE user_id=p_driver_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Driver profile not found'; END IF;
 IF p_status='approved' THEN
  IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0) THEN
    v_missing:=array_append(v_missing,'driver_selected_service_area');
  END IF;
  IF EXISTS(
    SELECT 1 FROM public.driver_profiles dp
    CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) x(area_id)
    LEFT JOIN public.service_areas sa ON sa.id=x.area_id AND sa.active=true
    WHERE dp.user_id=p_driver_id AND sa.id IS NULL
  ) THEN v_missing:=array_append(v_missing,'active_service_area'); END IF;
  IF EXISTS(
    SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=p_driver_id
      AND cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))>0
      AND NOT (COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)
  ) THEN v_missing:=array_append(v_missing,'admin_service_area_limit'); END IF;
  FOREACH v_doc_type IN ARRAY ARRAY['license','rc','identity'] LOOP
   SELECT d.review_status INTO v_doc_status FROM public.driver_documents d WHERE d.driver_id=p_driver_id AND d.document_type=v_doc_type ORDER BY d.created_at DESC,d.id DESC LIMIT 1;
   IF v_doc_status IS DISTINCT FROM 'approved' THEN v_missing:=array_append(v_missing,v_doc_type); END IF;
  END LOOP;
  IF NOT EXISTS(SELECT 1 FROM public.vehicles v WHERE v.driver_id=p_driver_id AND v.verification_status='approved') THEN v_missing:=array_append(v_missing,'approved_vehicle'); END IF;
  IF cardinality(v_missing)>0 THEN RAISE EXCEPTION 'Driver cannot be approved. Missing requirements: %',array_to_string(v_missing,', '); END IF;
 END IF;
 UPDATE public.driver_profiles SET verification_status=p_status,online=false,review_note=CASE WHEN p_status='rejected' THEN v_note ELSE NULL END WHERE user_id=p_driver_id;
 UPDATE public.vehicles SET active=(p_status='approved' AND verification_status='approved') WHERE driver_id=p_driver_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'driver_status_updated','driver',p_driver_id,jsonb_build_object(
  'old_status',v_old_status,'new_status',p_status,'review_note',CASE WHEN p_status='rejected' THEN v_note ELSE NULL END,
  'approval_requires_latest_documents',ARRAY['license','rc','identity'],'approval_requires_approved_vehicle',true,
  'approval_requires_driver_selected_active_service_area',true));
 v_title:=CASE p_status WHEN 'approved' THEN 'Driver application approved | आवेदन स्वीकृत' WHEN 'rejected' THEN 'Driver application rejected | आवेदन अस्वीकृत' ELSE 'Driver account suspended | खाता निलंबित' END;
 v_body:=CASE p_status WHEN 'approved' THEN 'Your driver application is approved. You can go online when an approved active vehicle is available. | आपका ड्राइवर आवेदन स्वीकृत है।' WHEN 'rejected' THEN 'Your driver application was rejected. Reason: '||v_note||' | कारण: '||v_note ELSE 'Your driver account has been suspended. Contact support for help. | सहायता के लिए सपोर्ट से संपर्क करें।' END;
 INSERT INTO public.notifications(user_id,title,body) VALUES(p_driver_id,v_title,v_body);
 RETURN true;
END;
$function$;

-- Keep grants aligned with the existing authenticated RPC access.
GRANT EXECUTE ON FUNCTION public.driver_set_online(boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_list_open_taxi_bookings() TO authenticated;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text,text) TO authenticated;

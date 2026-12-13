-- v317: Outstation uses driver/customer-selected verified Google Places, not the legacy 91-area whitelist.
-- Keep service_areas only for Local Taxi terrain/fare configuration and local booking dispatch.
DROP TRIGGER IF EXISTS shared_taxi_trip_service_area_guard ON public.shared_taxi_trips;
DROP FUNCTION IF EXISTS public.guard_shared_taxi_trip_service_areas();

-- Remove the legacy destination-locality whitelist for Local/Outstation booking destinations.
-- Local Taxi pickup fare classification remains Admin-managed and is handled separately.
DROP TRIGGER IF EXISTS taxi_booking_destination_service_area_guard ON public.bookings;
DROP FUNCTION IF EXISTS public.guard_taxi_booking_destination_in_service_area();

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

  END IF;

  UPDATE public.driver_profiles SET online=COALESCE(p_online,false) WHERE user_id=v_user;
  RETURN true;
END;
$function$;
GRANT EXECUTE ON FUNCTION public.driver_set_online(boolean) TO authenticated;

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
  'service_area_selection_required_for_driver_approval',false));
 v_title:=CASE p_status WHEN 'approved' THEN 'Driver application approved | आवेदन स्वीकृत' WHEN 'rejected' THEN 'Driver application rejected | आवेदन अस्वीकृत' ELSE 'Driver account suspended | खाता निलंबित' END;
 v_body:=CASE p_status WHEN 'approved' THEN 'Your driver application is approved. You can go online when an approved active vehicle is available. | आपका ड्राइवर आवेदन स्वीकृत है।' WHEN 'rejected' THEN 'Your driver application was rejected. Reason: '||v_note||' | कारण: '||v_note ELSE 'Your driver account has been suspended. Contact support for help. | सहायता के लिए सपोर्ट से संपर्क करें।' END;
 INSERT INTO public.notifications(user_id,title,body) VALUES(p_driver_id,v_title,v_body);
 RETURN true;
END;
$function$;
GRANT EXECUTE ON FUNCTION public.admin_set_driver_status(uuid,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.customer_list_available_sharing_trips()
RETURNS TABLE (
  id uuid,
  pickup text,
  drop_location text,
  departure_at timestamptz,
  total_seats integer,
  available_seats integer,
  fare_per_seat numeric,
  pickup_district text,
  pickup_locality text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Login required';
  END IF;

  RETURN QUERY
  SELECT
    t.id,
    t.pickup,
    t.drop_location,
    t.departure_at,
    t.total_seats,
    t.available_seats,
    t.fare_per_seat,
    t.pickup_district,
    t.pickup_locality
  FROM public.shared_taxi_trips t
  JOIN public.driver_profiles dp ON dp.user_id = t.driver_id
  JOIN public.vehicles v ON v.id = t.vehicle_id AND v.driver_id = t.driver_id
  WHERE t.status = 'scheduled'
    AND t.available_seats > 0
    AND t.departure_at >= now() + interval '2 hours'
    AND dp.verification_status = 'approved'
    AND dp.online = true
    AND v.active = true
    AND v.verification_status = 'approved'
  ORDER BY t.departure_at ASC;
END;
$function$;
REVOKE ALL ON FUNCTION public.customer_list_available_sharing_trips() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_list_available_sharing_trips() TO authenticated;

CREATE OR REPLACE FUNCTION public.create_taxi_booking_with_quote_server_multistop(
 p_customer_id uuid,p_booking_type text,p_vehicle_category text,p_pickup text,p_drop_location text,
 p_scheduled_at timestamptz,p_distance_km numeric,p_distance_source text,
 p_pickup_latitude double precision DEFAULT NULL,p_pickup_longitude double precision DEFAULT NULL,
 p_drop_latitude double precision DEFAULT NULL,p_drop_longitude double precision DEFAULT NULL,
 p_pickup_place_id text DEFAULT NULL,p_drop_place_id text DEFAULT NULL,p_stops jsonb DEFAULT '[]'::jsonb
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp'
AS $function$
DECLARE v_id uuid; v_stops jsonb:=coalesce(p_stops,'[]'::jsonb); v_stop jsonb;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' THEN RAISE EXCEPTION 'Server-side booking creation only'; END IF;
 IF jsonb_typeof(v_stops)<>'array' OR jsonb_array_length(v_stops)>2 THEN RAISE EXCEPTION 'At most 2 ordered route stops are allowed'; END IF;
 IF p_booking_type<>'outstation_personal' AND jsonb_array_length(v_stops)>0 THEN RAISE EXCEPTION 'Intermediate stops are only supported for Outstation Personal'; END IF;
 FOR v_stop IN SELECT value FROM jsonb_array_elements(v_stops) LOOP
  IF jsonb_typeof(v_stop)<>'object' OR nullif(trim(v_stop->>'address'),'') IS NULL
   OR length(v_stop->>'address')>300 OR length(coalesce(v_stop->>'place_id',''))>300
   OR NULLIF(trim(v_stop->>'place_id'),'') IS NULL
   OR v_stop->>'latitude' IS NULL OR v_stop->>'longitude' IS NULL
   OR (v_stop->>'latitude')::double precision NOT BETWEEN -90 AND 90
   OR (v_stop->>'longitude')::double precision NOT BETWEEN -180 AND 180 THEN
    RAISE EXCEPTION 'Invalid route stop';
  END IF;
 END LOOP;
 v_id:=public.create_taxi_booking_with_quote_server(p_customer_id,p_booking_type,p_vehicle_category,p_pickup,p_drop_location,
  p_scheduled_at,p_distance_km,p_distance_source,p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_pickup_place_id,p_drop_place_id);
 UPDATE public.bookings SET route_stops=v_stops WHERE id=v_id;
 RETURN v_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_taxi_booking_with_quote_server_multistop(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text,jsonb) TO service_role;

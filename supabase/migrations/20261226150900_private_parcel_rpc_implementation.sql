-- Move the verified privileged implementation to the private schema; public RPCs are invoker wrappers.
-- Published driver trip remains authoritative; client cannot supply status, price, driver or coordinates.
CREATE OR REPLACE FUNCTION private.create_customer_parcel_booking(
 p_booking_id uuid,p_trip_id uuid,p_pickup text,p_drop text,p_details jsonb,p_photo_path text DEFAULT NULL
) RETURNS public.parcel_bookings
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); t public.shared_taxi_trips%ROWTYPE; b public.parcel_bookings%ROWTYPE;
 d jsonb; w numeric; pickup_date date; sender_phone text; receiver_phone text; description text; sender_name text; receiver_name text; packing text;
BEGIN
 IF u IS NULL OR NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=u AND p.account_status='active') THEN RAISE EXCEPTION 'Active customer login required' USING ERRCODE='insufficient_privilege'; END IF;
 IF p_booking_id IS NULL OR p_trip_id IS NULL OR jsonb_typeof(p_details) IS DISTINCT FROM 'object'
 OR EXISTS(SELECT 1 FROM jsonb_object_keys(p_details) k WHERE k NOT IN ('description','sender_name','sender_phone','receiver_name','receiver_phone','weight_kg','size','pickup_date','contact_name','contact_phone')) THEN RAISE EXCEPTION 'Invalid parcel details'; END IF;
 description:=btrim(coalesce(p_details->>'description','')); sender_name:=btrim(coalesce(p_details->>'sender_name','')); receiver_name:=btrim(coalesce(p_details->>'receiver_name',''));
 sender_phone:=regexp_replace(coalesce(p_details->>'sender_phone',''),'[^0-9]','','g'); receiver_phone:=regexp_replace(coalesce(p_details->>'receiver_phone',''),'[^0-9]','','g');
 packing:=btrim(coalesce(p_details->>'size',''));
 IF length(description) NOT BETWEEN 1 AND 1000 OR length(sender_name) NOT BETWEEN 1 AND 150 OR length(receiver_name) NOT BETWEEN 1 AND 150 OR length(packing)>120
 OR sender_phone !~ '^[6-9][0-9]{9}$' OR receiver_phone !~ '^[6-9][0-9]{9}$'
 OR length(coalesce(p_details->>'weight_kg',''))>16 OR coalesce(p_details->>'weight_kg','') !~ '^[0-9]+(\.[0-9]+)?$' THEN RAISE EXCEPTION 'Valid sender, receiver, weight and parcel description required';END IF;
 w:=(p_details->>'weight_kg')::numeric;
 IF w<=0 OR w>500 THEN RAISE EXCEPTION 'Parcel weight must be 0–500 kg'; END IF;
 IF coalesce(p_details->>'pickup_date','')<>'' THEN
  IF p_details->>'pickup_date' !~ '^\d{4}-\d{2}-\d{2}$' THEN RAISE EXCEPTION 'Invalid parcel travel date'; END IF;
  pickup_date:=(p_details->>'pickup_date')::date;
 END IF;
 IF p_photo_path IS NOT NULL AND (p_photo_path !~ ('^'||u::text||'/0-'||replace(p_booking_id::text,'-','')||'\.(jpg|jpeg|png|webp)$') OR
  NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='parcel-private' AND o.name=p_photo_path AND o.owner_id=u::text)) THEN RAISE EXCEPTION 'Owned parcel photo is required'; END IF;
 d:=jsonb_build_object('description',description,'sender_name',sender_name,'sender_phone',sender_phone,'receiver_name',receiver_name,'receiver_phone',receiver_phone,'weight_kg',w,'size',packing,'contact_name',sender_name,'contact_phone',sender_phone);
 IF p_photo_path IS NOT NULL THEN d:=d||jsonb_build_object('photo_path',p_photo_path); END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('dsafar:parcel:'||p_booking_id::text,0));
 SELECT * INTO b FROM public.parcel_bookings WHERE id=p_booking_id;
 IF FOUND THEN
  IF b.customer_id<>u OR b.shared_trip_id IS DISTINCT FROM p_trip_id OR lower(btrim(b.pickup)) IS DISTINCT FROM lower(btrim(p_pickup)) OR lower(btrim(b.drop_location)) IS DISTINCT FROM lower(btrim(p_drop)) OR
     (b.parcel_details-'pickup_date'-'pickup_departure_at') IS DISTINCT FROM d OR (pickup_date IS NOT NULL AND b.parcel_details->>'pickup_date' IS DISTINCT FROM pickup_date::text) THEN
     RAISE EXCEPTION 'Parcel request already used' USING ERRCODE='insufficient_privilege';
  END IF;
  RETURN b;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.platform_service_settings s WHERE s.service_key='parcel' AND s.enabled) OR NOT EXISTS(SELECT 1 FROM public.platform_service_settings s WHERE s.service_key='sharing_taxi' AND s.enabled) THEN RAISE EXCEPTION 'Parcel service coming soon'; END IF;
 SELECT * INTO t FROM public.shared_taxi_trips WHERE id=p_trip_id FOR UPDATE;
 IF NOT FOUND OR t.status<>'scheduled' OR t.departure_at<=now() OR t.fare_cutoff_at<=now() OR t.available_seats<=0 OR t.fare_locked_at IS NOT NULL
 OR lower(btrim(t.pickup)) IS DISTINCT FROM lower(btrim(p_pickup)) OR lower(btrim(t.drop_location)) IS DISTINCT FROM lower(btrim(p_drop))
 OR t.pickup_latitude IS NULL OR t.pickup_longitude IS NULL OR t.drop_latitude IS NULL OR t.drop_longitude IS NULL
 OR nullif(t.pickup_place_id,'') IS NULL OR nullif(t.drop_place_id,'') IS NULL
 OR (pickup_date IS NOT NULL AND pickup_date<>(t.departure_at AT TIME ZONE 'Asia/Kolkata')::date)
 OR NOT EXISTS(SELECT 1 FROM public.driver_profiles dp JOIN public.vehicles v ON v.id=t.vehicle_id AND v.driver_id=dp.user_id
   WHERE dp.user_id=t.driver_id AND dp.verification_status='approved' AND dp.online AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified)
 OR NOT public.replacement_driver_documents_are_current(t.driver_id,t.departure_at)
 OR NOT public.replacement_vehicle_documents_are_current(t.driver_id,t.vehicle_id,t.departure_at)
 THEN RAISE EXCEPTION 'Selected scheduled route is no longer eligible';END IF;
 d:=d||jsonb_build_object('pickup_date',(t.departure_at AT TIME ZONE 'Asia/Kolkata')::date::text,'pickup_departure_at',t.departure_at);
 INSERT INTO public.parcel_bookings(id,customer_id,pickup,drop_location,parcel_details,status,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,pickup_place_id,drop_place_id,shared_trip_id)
 VALUES(p_booking_id,u,t.pickup,t.drop_location,d,'pending',t.pickup_latitude,t.pickup_longitude,t.drop_latitude,t.drop_longitude,t.pickup_place_id,t.drop_place_id,t.id) RETURNING * INTO b;
 RETURN b;
END $$;
REVOKE ALL ON FUNCTION private.create_customer_parcel_booking(uuid,uuid,text,text,jsonb,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.create_customer_parcel_booking(uuid,uuid,text,text,jsonb,text) TO authenticated;
CREATE OR REPLACE FUNCTION private.customer_cancel_pending_parcel(p_booking_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE b public.parcel_bookings%ROWTYPE;u uuid:=auth.uid();
BEGIN
 IF u IS NULL THEN RAISE EXCEPTION 'Login required' USING ERRCODE='insufficient_privilege';END IF;
 SELECT * INTO b FROM public.parcel_bookings WHERE id=p_booking_id AND customer_id=u FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Parcel not found' USING ERRCODE='insufficient_privilege';END IF;
 IF b.status='cancelled' THEN RETURN true;END IF;
 IF b.status<>'pending' OR b.assigned_driver_id IS NOT NULL OR b.assigned_vehicle_id IS NOT NULL
 OR EXISTS(SELECT 1 FROM public.parcel_driver_requests r WHERE r.parcel_booking_id=b.id AND r.status IN ('offered','queued','accepted')) THEN RAISE EXCEPTION 'Contact Devbhoomi Safar after driver assignment';END IF;
 UPDATE public.parcel_bookings SET status='cancelled' WHERE id=b.id;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION private.customer_cancel_pending_parcel(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.customer_cancel_pending_parcel(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_customer_parcel_booking(
 p_booking_id uuid,p_trip_id uuid,p_pickup text,p_drop text,p_details jsonb,p_photo_path text DEFAULT NULL
) RETURNS public.parcel_bookings
LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.create_customer_parcel_booking(p_booking_id,p_trip_id,p_pickup,p_drop,p_details,p_photo_path)
$$;
CREATE OR REPLACE FUNCTION public.customer_cancel_pending_parcel(p_booking_id uuid)
RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.customer_cancel_pending_parcel(p_booking_id)
$$;
REVOKE ALL ON FUNCTION public.create_customer_parcel_booking(uuid,uuid,text,text,jsonb,text),public.customer_cancel_pending_parcel(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.create_customer_parcel_booking(uuid,uuid,text,text,jsonb,text),public.customer_cancel_pending_parcel(uuid) TO authenticated;

-- v440: Include Home Pickup distance validation/charge in the same atomic passenger booking transaction.
-- Prevents a passenger/insurance booking from persisting if Home Pickup distance cannot be saved.
-- Staging/branch validation only; do not apply to Live without explicit approval.

DROP FUNCTION IF EXISTS public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text);
DROP FUNCTION IF EXISTS private.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text);

CREATE OR REPLACE FUNCTION private.book_sharing_seat_numbers_with_passengers(
  p_trip_id uuid, p_seat_codes text[], p_passengers jsonb,
  p_pickup_option text DEFAULT 'self', p_home_pickup_address text DEFAULT NULL,
  p_home_pickup_distance_km numeric DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_booking_id uuid; v_count integer; v_passenger_count integer;
  v_invalid_count integer; v_distinct_seats integer;
  v_passenger jsonb; v_passenger_id uuid;
  v_pickup_option text := lower(trim(coalesce(p_pickup_option,'self')));
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_seat_codes IS NULL OR cardinality(p_seat_codes)<1 THEN RAISE EXCEPTION 'कम-से-कम एक सीट चुनें।'; END IF;
  SELECT count(*),count(DISTINCT trim(x)) INTO v_count,v_distinct_seats FROM unnest(p_seat_codes) AS x;
  IF v_count<>v_distinct_seats OR EXISTS (SELECT 1 FROM unnest(p_seat_codes) x WHERE trim(coalesce(x,''))='') THEN
    RAISE EXCEPTION 'Seat selection invalid or duplicated';
  END IF;
  IF v_pickup_option='home' THEN
    IF p_home_pickup_distance_km IS NULL OR p_home_pickup_distance_km<=0 OR p_home_pickup_distance_km>100 THEN
      RAISE EXCEPTION 'Home Pickup distance must be between 0 and 100 km';
    END IF;
  ELSIF p_home_pickup_distance_km IS NOT NULL THEN
    RAISE EXCEPTION 'Home Pickup distance is only valid for Home Pickup bookings';
  END IF;
  IF jsonb_typeof(p_passengers) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'हर चुनी हुई सीट के लिए यात्री का विवरण जरूरी है।'; END IF;
  SELECT count(*),count(*) FILTER (WHERE
    jsonb_typeof(x) IS DISTINCT FROM 'object'
    OR nullif(trim(x->>'seat_code'),'') IS NULL
    OR length(trim(coalesce(x->>'full_name',''))) NOT BETWEEN 2 AND 120
    OR NOT CASE WHEN coalesce(x->>'age','') ~ '^[0-9]{1,3}$' THEN (x->>'age')::integer BETWEEN 1 AND 110 ELSE false END
    OR coalesce(x->>'gender','') NOT IN ('female','male','other','prefer_not_to_say')
    OR regexp_replace(coalesce(x->>'phone',''),'[^0-9]','','g') !~ '^[0-9]{10,15}$'
    OR x->>'insurance_consent' IS DISTINCT FROM 'true'
  ) INTO v_passenger_count,v_invalid_count FROM jsonb_array_elements(p_passengers) x;
  IF v_passenger_count<>v_count OR v_invalid_count>0 THEN RAISE EXCEPTION 'हर चुनी हुई सीट के लिए सही यात्री विवरण और Insurance consent जरूरी है।'; END IF;
  IF (SELECT count(DISTINCT trim(x->>'seat_code')) FROM jsonb_array_elements(p_passengers) x)<>v_count
    OR EXISTS (SELECT 1 FROM jsonb_array_elements(p_passengers) x WHERE NOT EXISTS (SELECT 1 FROM unnest(p_seat_codes) s WHERE trim(s)=trim(x->>'seat_code')))
    OR EXISTS (SELECT 1 FROM unnest(p_seat_codes) s WHERE NOT EXISTS (SELECT 1 FROM jsonb_array_elements(p_passengers) x WHERE trim(x->>'seat_code')=trim(s))) THEN
    RAISE EXCEPTION 'Passenger details must match every selected seat exactly once.';
  END IF;

  -- All following operations run in the same PostgreSQL transaction.
  v_booking_id:=public.book_sharing_seat_numbers(p_trip_id,p_seat_codes,p_pickup_option,p_home_pickup_address);
  IF v_pickup_option='home' THEN
    PERFORM public.customer_set_sharing_home_pickup_distance(v_booking_id,p_home_pickup_distance_km);
  END IF;

  FOR v_passenger IN SELECT value FROM jsonb_array_elements(p_passengers) LOOP
    INSERT INTO public.sharing_booking_passengers(booking_id,trip_id,customer_id,seat_code,full_name,age,gender,phone,insurance_consent,insurance_consent_at)
    VALUES(v_booking_id,p_trip_id,auth.uid(),trim(v_passenger->>'seat_code'),trim(v_passenger->>'full_name'),
      (v_passenger->>'age')::smallint,v_passenger->>'gender',regexp_replace(v_passenger->>'phone','[^0-9]','','g'),true,now())
    RETURNING id INTO v_passenger_id;
    INSERT INTO public.sharing_passenger_insurance(passenger_id,provider_key,status)
    VALUES(v_passenger_id,'unconfigured','awaiting_provider');
  END LOOP;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_passenger_details_saved','shared_taxi_booking',v_booking_id,
    jsonb_build_object('trip_id',p_trip_id,'seat_codes',to_jsonb(p_seat_codes),'passenger_count',v_passenger_count,
      'insurance_status','awaiting_provider','insurer_api_configured',false,
      'pickup_option',v_pickup_option,'home_pickup_distance_km',p_home_pickup_distance_km));
  RETURN v_booking_id;
END
$function$;

CREATE OR REPLACE FUNCTION public.book_sharing_seat_numbers_with_passengers(
  p_trip_id uuid, p_seat_codes text[], p_passengers jsonb,
  p_pickup_option text DEFAULT 'self', p_home_pickup_address text DEFAULT NULL,
  p_home_pickup_distance_km numeric DEFAULT NULL
) RETURNS uuid
LANGUAGE sql SECURITY INVOKER
SET search_path=''
AS $function$
  SELECT private.book_sharing_seat_numbers_with_passengers($1,$2,$3,$4,$5,$6);
$function$;

REVOKE ALL ON FUNCTION private.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text,numeric) TO authenticated;
REVOKE ALL ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text,numeric) TO authenticated;
NOTIFY pgrst, 'reload schema';

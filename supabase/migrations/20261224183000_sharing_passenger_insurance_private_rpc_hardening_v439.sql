-- v439: Move privileged Sharing passenger insurance logic behind private-schema helpers.
-- Public RPC entry points are SECURITY INVOKER; private helpers enforce auth.uid()/admin permission.
-- This is branch/staging work only. Never apply to Live without explicit approval.

CREATE SCHEMA IF NOT EXISTS private;
GRANT USAGE ON SCHEMA private TO authenticated;

-- Atomic writer: all writes, seat reservation and passenger/insurance rows share one transaction.
CREATE OR REPLACE FUNCTION private.book_sharing_seat_numbers_with_passengers(
  p_trip_id uuid, p_seat_codes text[], p_passengers jsonb,
  p_pickup_option text DEFAULT 'self', p_home_pickup_address text DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path=''
AS $function$
DECLARE
  v_booking_id uuid; v_count integer; v_passenger_count integer;
  v_invalid_count integer; v_distinct_seats integer;
  v_passenger jsonb; v_passenger_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_seat_codes IS NULL OR cardinality(p_seat_codes)<1 THEN RAISE EXCEPTION 'कम-से-कम एक सीट चुनें।'; END IF;
  SELECT count(*),count(DISTINCT trim(x)) INTO v_count,v_distinct_seats FROM unnest(p_seat_codes) AS x;
  IF v_count<>v_distinct_seats OR EXISTS (SELECT 1 FROM unnest(p_seat_codes) x WHERE trim(coalesce(x,''))='') THEN
    RAISE EXCEPTION 'Seat selection invalid or duplicated';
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
  v_booking_id:=public.book_sharing_seat_numbers(p_trip_id,p_seat_codes,p_pickup_option,p_home_pickup_address);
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
      'insurance_status','awaiting_provider','insurer_api_configured',false));
  RETURN v_booking_id;
END
$function$;

CREATE OR REPLACE FUNCTION public.book_sharing_seat_numbers_with_passengers(
  p_trip_id uuid, p_seat_codes text[], p_passengers jsonb,
  p_pickup_option text DEFAULT 'self', p_home_pickup_address text DEFAULT NULL
) RETURNS uuid
LANGUAGE sql SECURITY INVOKER
SET search_path=''
AS $function$
  SELECT private.book_sharing_seat_numbers_with_passengers($1,$2,$3,$4,$5);
$function$;

-- Customer status helper: returns only the authenticated customer's own passenger records.
CREATE OR REPLACE FUNCTION private.get_my_sharing_passenger_insurance()
RETURNS TABLE(
  passenger_id uuid, booking_id uuid, trip_id uuid, seat_code text, full_name text,
  insurance_status text, provider_key text, policy_reference text, issued_at timestamptz, updated_at timestamptz
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=''
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required' USING ERRCODE='42501'; END IF;
  RETURN QUERY
  SELECT p.id,p.booking_id,p.trip_id,p.seat_code,p.full_name,i.status,i.provider_key,i.policy_reference,i.issued_at,i.updated_at
  FROM public.sharing_booking_passengers p
  JOIN public.sharing_passenger_insurance i ON i.passenger_id=p.id
  WHERE p.customer_id=auth.uid()
  ORDER BY p.created_at DESC LIMIT 500;
END
$function$;

CREATE OR REPLACE FUNCTION public.get_my_sharing_passenger_insurance()
RETURNS TABLE(
  passenger_id uuid, booking_id uuid, trip_id uuid, seat_code text, full_name text,
  insurance_status text, provider_key text, policy_reference text, issued_at timestamptz, updated_at timestamptz
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path=''
AS $function$
  SELECT * FROM private.get_my_sharing_passenger_insurance();
$function$;

-- Admin manifest helper: permission check occurs inside the private privileged function.
CREATE OR REPLACE FUNCTION private.admin_list_sharing_passenger_insurance()
RETURNS TABLE(
  passenger_id uuid, booking_id uuid, trip_id uuid, seat_code text,
  full_name text, age smallint, gender text, phone text,
  insurance_status text, provider_key text, policy_reference text, issued_at timestamptz
)
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.admin_has_permission('booking_management') THEN
    RAISE EXCEPTION 'Booking management permission required' USING ERRCODE='42501';
  END IF;
  RETURN QUERY
  SELECT p.id,p.booking_id,p.trip_id,p.seat_code,p.full_name,p.age,p.gender,p.phone,
    i.status,i.provider_key,i.policy_reference,i.issued_at
  FROM public.sharing_booking_passengers p
  JOIN public.sharing_passenger_insurance i ON i.passenger_id=p.id
  ORDER BY p.created_at DESC LIMIT 1000;
END
$function$;

CREATE OR REPLACE FUNCTION public.admin_list_sharing_passenger_insurance()
RETURNS TABLE(
  passenger_id uuid, booking_id uuid, trip_id uuid, seat_code text,
  full_name text, age smallint, gender text, phone text,
  insurance_status text, provider_key text, policy_reference text, issued_at timestamptz
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path=''
AS $function$
  SELECT * FROM private.admin_list_sharing_passenger_insurance();
$function$;

-- Trigger implementation lives in private schema and is not an exposed RPC.
CREATE OR REPLACE FUNCTION private.sync_sharing_passenger_insurance_booking_status()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path=''
AS $function$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('cancelled','rejected','declined') THEN
    UPDATE public.sharing_passenger_insurance i
    SET status='cancelled',updated_at=now()
    FROM public.sharing_booking_passengers p
    WHERE p.id=i.passenger_id AND p.booking_id=NEW.id
      AND i.status IN ('awaiting_provider','submitted');
  END IF;
  RETURN NEW;
END
$function$;

DROP TRIGGER IF EXISTS trg_sync_sharing_passenger_insurance_booking_status ON public.shared_taxi_bookings;
CREATE TRIGGER trg_sync_sharing_passenger_insurance_booking_status
AFTER UPDATE OF status ON public.shared_taxi_bookings
FOR EACH ROW EXECUTE FUNCTION private.sync_sharing_passenger_insurance_booking_status();

REVOKE ALL ON FUNCTION private.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.get_my_sharing_passenger_insurance() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.admin_list_sharing_passenger_insurance() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION private.sync_sharing_passenger_insurance_booking_status() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.get_my_sharing_passenger_insurance() TO authenticated;
GRANT EXECUTE ON FUNCTION private.admin_list_sharing_passenger_insurance() TO authenticated;

REVOKE ALL ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.get_my_sharing_passenger_insurance() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_list_sharing_passenger_insurance() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_sharing_passenger_insurance() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_sharing_passenger_insurance() TO authenticated;

-- Retire the earlier public trigger function; trigger now points to private implementation.
DROP FUNCTION IF EXISTS public.sync_sharing_passenger_insurance_booking_status();
NOTIFY pgrst, 'reload schema';

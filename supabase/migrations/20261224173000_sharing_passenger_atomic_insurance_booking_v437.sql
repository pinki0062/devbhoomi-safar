-- v437: Atomic Sharing Taxi seat + passenger + insurance-intent booking.
-- Branch-only. Do NOT apply to Live/Production Supabase without explicit approval.
-- Existing fare, seat inventory, pickup, notification and booking guards remain authoritative.
-- Insurer API is not configured in this branch: records remain awaiting_provider and
-- no policy reference / issued status is fabricated.

CREATE TABLE IF NOT EXISTS public.sharing_booking_passengers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES public.shared_taxi_bookings(id) ON DELETE CASCADE,
  trip_id uuid NOT NULL REFERENCES public.shared_taxi_trips(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  seat_code text NOT NULL CHECK (length(trim(seat_code)) BETWEEN 1 AND 12),
  full_name text NOT NULL CHECK (length(trim(full_name)) BETWEEN 2 AND 120),
  age smallint NOT NULL CHECK (age BETWEEN 1 AND 110),
  gender text NOT NULL CHECK (gender IN ('female','male','other','prefer_not_to_say')),
  phone text NOT NULL CHECK (phone ~ '^[0-9]{10,15}$'),
  insurance_consent boolean NOT NULL DEFAULT false,
  insurance_consent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (booking_id, seat_code),
  CHECK ((insurance_consent AND insurance_consent_at IS NOT NULL)
      OR (NOT insurance_consent AND insurance_consent_at IS NULL))
);

CREATE INDEX IF NOT EXISTS sharing_booking_passengers_booking_idx
  ON public.sharing_booking_passengers(booking_id);
CREATE INDEX IF NOT EXISTS sharing_booking_passengers_customer_idx
  ON public.sharing_booking_passengers(customer_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.sharing_passenger_insurance (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id uuid NOT NULL UNIQUE REFERENCES public.sharing_booking_passengers(id) ON DELETE CASCADE,
  provider_key text NOT NULL DEFAULT 'unconfigured',
  status text NOT NULL DEFAULT 'awaiting_provider'
    CHECK (status IN ('awaiting_provider','submitted','issued','failed','cancelled')),
  provider_request_id text,
  policy_reference text UNIQUE,
  issued_at timestamptz,
  provider_response jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (
    (status = 'issued' AND nullif(trim(policy_reference),'') IS NOT NULL
      AND issued_at IS NOT NULL AND nullif(trim(provider_request_id),'') IS NOT NULL)
    OR status <> 'issued'
  )
);

ALTER TABLE public.sharing_booking_passengers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sharing_passenger_insurance ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.sharing_booking_passengers FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.sharing_passenger_insurance FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.book_sharing_seat_numbers_with_passengers(
  p_trip_id uuid,
  p_seat_codes text[],
  p_passengers jsonb,
  p_pickup_option text DEFAULT 'self',
  p_home_pickup_address text DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $function$
DECLARE
  v_booking_id uuid;
  v_count integer;
  v_passenger_count integer;
  v_invalid_count integer;
  v_distinct_seats integer;
  v_inserted integer;
  v_passenger jsonb;
  v_passenger_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_seat_codes IS NULL OR cardinality(p_seat_codes) < 1 THEN
    RAISE EXCEPTION 'कम-से-कम एक सीट चुनें।';
  END IF;
  SELECT count(*), count(DISTINCT trim(x))
    INTO v_count, v_distinct_seats
  FROM unnest(p_seat_codes) AS x;
  IF v_count <> v_distinct_seats OR EXISTS (
    SELECT 1 FROM unnest(p_seat_codes) x WHERE trim(coalesce(x,'')) = ''
  ) THEN RAISE EXCEPTION 'Seat selection invalid or duplicated'; END IF;

  IF jsonb_typeof(p_passengers) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'हर चुनी हुई सीट के लिए यात्री का विवरण जरूरी है।';
  END IF;
  SELECT count(*),
         count(*) FILTER (WHERE
           jsonb_typeof(x) IS DISTINCT FROM 'object'
           OR nullif(trim(x->>'seat_code'),'') IS NULL
           OR length(trim(coalesce(x->>'full_name',''))) NOT BETWEEN 2 AND 120
           OR coalesce(x->>'age','') !~ '^[0-9]{1,3}$'
           OR CASE WHEN coalesce(x->>'age','') ~ '^[0-9]{1,3}
           OR coalesce(x->>'gender','') NOT IN ('female','male','other','prefer_not_to_say')
           OR regexp_replace(coalesce(x->>'phone',''),'[^0-9]','','g') !~ '^[0-9]{10,15}$'
           OR x->>'insurance_consent' IS DISTINCT FROM 'true'
         )
    INTO v_passenger_count,v_invalid_count
  FROM jsonb_array_elements(p_passengers) x;

  IF v_passenger_count <> v_count OR v_invalid_count > 0 THEN
    RAISE EXCEPTION 'हर चुनी हुई सीट के लिए सही यात्री विवरण और Insurance consent जरूरी है।';
  END IF;
  IF (SELECT count(DISTINCT trim(x->>'seat_code')) FROM jsonb_array_elements(p_passengers) x) <> v_count
     OR EXISTS (
       SELECT 1 FROM jsonb_array_elements(p_passengers) x
       WHERE NOT EXISTS (
         SELECT 1 FROM unnest(p_seat_codes) s WHERE trim(s)=trim(x->>'seat_code')
       )
     )
     OR EXISTS (
       SELECT 1 FROM unnest(p_seat_codes) s
       WHERE NOT EXISTS (
         SELECT 1 FROM jsonb_array_elements(p_passengers) x
         WHERE trim(x->>'seat_code')=trim(s)
       )
     ) THEN
    RAISE EXCEPTION 'Passenger details must match every selected seat exactly once.';
  END IF;

  -- This call reserves seats and creates the legacy booking in the same PostgreSQL
  -- transaction. Any passenger/insurance insert error below rolls everything back.
  v_booking_id := public.book_sharing_seat_numbers(
    p_trip_id,p_seat_codes,p_pickup_option,p_home_pickup_address
  );

  FOR v_passenger IN SELECT value FROM jsonb_array_elements(p_passengers)
  LOOP
    INSERT INTO public.sharing_booking_passengers(
      booking_id,trip_id,customer_id,seat_code,full_name,age,gender,phone,
      insurance_consent,insurance_consent_at
    ) VALUES (
      v_booking_id,p_trip_id,auth.uid(),trim(v_passenger->>'seat_code'),
      trim(v_passenger->>'full_name'),(v_passenger->>'age')::smallint,
      v_passenger->>'gender',
      regexp_replace(v_passenger->>'phone','[^0-9]','','g'),
      true,now()
    ) RETURNING id INTO v_passenger_id;

    INSERT INTO public.sharing_passenger_insurance(passenger_id,provider_key,status)
    VALUES(v_passenger_id,'unconfigured','awaiting_provider');
  END LOOP;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_passenger_details_saved','shared_taxi_booking',v_booking_id,
    jsonb_build_object(
      'trip_id',p_trip_id,
      'seat_codes',to_jsonb(p_seat_codes),
      'passenger_count',v_passenger_count,
      'insurance_status','awaiting_provider',
      'insurer_api_configured',false
    ));

  RETURN v_booking_id;
END
$function$;

REVOKE ALL ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)
  FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)
  TO authenticated;
 THEN (x->>'age')::integer NOT BETWEEN 1 AND 110 ELSE true END
           OR coalesce(x->>'gender','') NOT IN ('female','male','other','prefer_not_to_say')
           OR regexp_replace(coalesce(x->>'phone',''),'[^0-9]','','g') !~ '^[0-9]{10,15}$'
           OR coalesce((x->>'insurance_consent')::boolean,false) IS DISTINCT FROM true
         )
    INTO v_passenger_count,v_invalid_count
  FROM jsonb_array_elements(p_passengers) x;

  IF v_passenger_count <> v_count OR v_invalid_count > 0 THEN
    RAISE EXCEPTION 'हर चुनी हुई सीट के लिए सही यात्री विवरण और Insurance consent जरूरी है।';
  END IF;
  IF (SELECT count(DISTINCT trim(x->>'seat_code')) FROM jsonb_array_elements(p_passengers) x) <> v_count
     OR EXISTS (
       SELECT 1 FROM jsonb_array_elements(p_passengers) x
       WHERE NOT (trim(x->>'seat_code') = ANY (
         SELECT array_agg(trim(s)) FROM unnest(p_seat_codes) s
       ))
     )
     OR EXISTS (
       SELECT 1 FROM unnest(p_seat_codes) s
       WHERE NOT EXISTS (
         SELECT 1 FROM jsonb_array_elements(p_passengers) x
         WHERE trim(x->>'seat_code')=trim(s)
       )
     ) THEN
    RAISE EXCEPTION 'Passenger details must match every selected seat exactly once.';
  END IF;

  -- This call reserves seats and creates the legacy booking in the same PostgreSQL
  -- transaction. Any passenger/insurance insert error below rolls everything back.
  v_booking_id := public.book_sharing_seat_numbers(
    p_trip_id,p_seat_codes,p_pickup_option,p_home_pickup_address
  );

  FOR v_passenger IN SELECT value FROM jsonb_array_elements(p_passengers)
  LOOP
    INSERT INTO public.sharing_booking_passengers(
      booking_id,trip_id,customer_id,seat_code,full_name,age,gender,phone,
      insurance_consent,insurance_consent_at
    ) VALUES (
      v_booking_id,p_trip_id,auth.uid(),trim(v_passenger->>'seat_code'),
      trim(v_passenger->>'full_name'),(v_passenger->>'age')::smallint,
      v_passenger->>'gender',
      regexp_replace(v_passenger->>'phone','[^0-9]','','g'),
      true,now()
    ) RETURNING id INTO v_passenger_id;

    INSERT INTO public.sharing_passenger_insurance(passenger_id,provider_key,status)
    VALUES(v_passenger_id,'unconfigured','awaiting_provider');
  END LOOP;

  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'sharing_passenger_details_saved','shared_taxi_booking',v_booking_id,
    jsonb_build_object(
      'trip_id',p_trip_id,
      'seat_codes',to_jsonb(p_seat_codes),
      'passenger_count',v_passenger_count,
      'insurance_status','awaiting_provider',
      'insurer_api_configured',false
    ));

  RETURN v_booking_id;
END
$function$;

REVOKE ALL ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)
  FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seat_numbers_with_passengers(uuid,text[],jsonb,text,text)
  TO authenticated;

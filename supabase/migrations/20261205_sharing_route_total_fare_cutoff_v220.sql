-- v220: Sharing fare is the fixed route total divided by confirmed seats at the
-- booking cutoff (the scheduled departure time itself).
-- Existing trips retain their historic per-seat price and are marked locked.

ALTER TABLE public.shared_taxi_trips
  ADD COLUMN IF NOT EXISTS total_route_fare numeric(12,2),
  ADD COLUMN IF NOT EXISTS fare_cutoff_at timestamptz,
  ADD COLUMN IF NOT EXISTS fare_locked_at timestamptz,
  ADD COLUMN IF NOT EXISTS fare_locked_seats integer;

UPDATE public.shared_taxi_trips
SET total_route_fare = COALESCE(total_route_fare, ROUND(fare_per_seat * total_seats, 2)),
    fare_cutoff_at = COALESCE(fare_cutoff_at, departure_at),
    fare_locked_at = COALESCE(fare_locked_at, created_at),
    fare_locked_seats = COALESCE(fare_locked_seats, total_seats - available_seats)
WHERE total_route_fare IS NULL OR fare_cutoff_at IS NULL OR fare_locked_at IS NULL OR fare_locked_seats IS NULL;

ALTER TABLE public.shared_taxi_trips
  ALTER COLUMN total_route_fare SET NOT NULL,
  ALTER COLUMN fare_cutoff_at SET NOT NULL;

ALTER TABLE public.shared_taxi_trips
  ADD CONSTRAINT shared_taxi_trips_total_route_fare_positive CHECK (total_route_fare > 0) NOT VALID;

CREATE INDEX IF NOT EXISTS shared_taxi_trips_fare_cutoff_idx
  ON public.shared_taxi_trips(fare_cutoff_at)
  WHERE fare_locked_at IS NULL AND status = 'scheduled';

-- Internal helper. Called only from the authenticated, SECURITY DEFINER RPCs below.
CREATE OR REPLACE FUNCTION public.finalize_due_sharing_trip_fares(p_trip_id uuid DEFAULT NULL)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_trip record;
  v_booked_seats integer;
  v_final_rate numeric;
  v_finalized integer := 0;
BEGIN
  FOR v_trip IN
    SELECT t.id, t.total_route_fare
    FROM public.shared_taxi_trips t
    WHERE t.fare_locked_at IS NULL
      AND t.fare_cutoff_at <= now()
      AND t.status IN ('scheduled', 'started')
      AND (p_trip_id IS NULL OR t.id = p_trip_id)
    ORDER BY t.fare_cutoff_at, t.id
    FOR UPDATE OF t
  LOOP
    SELECT COALESCE(SUM(b.seats_booked), 0)::integer
      INTO v_booked_seats
    FROM public.shared_taxi_bookings b
    WHERE b.trip_id = v_trip.id AND b.status = 'confirmed';

    IF v_booked_seats > 0 THEN
      v_final_rate := v_trip.total_route_fare / v_booked_seats;

      -- Allocate paise by cumulative seat share so the sum of booking amounts
      -- equals the route total exactly, despite currency rounding.
      WITH ordered_bookings AS (
        SELECT b.id, b.seats_booked,
          SUM(b.seats_booked) OVER (ORDER BY b.created_at, b.id ROWS UNBOUNDED PRECEDING) AS seats_through,
          SUM(b.seats_booked) OVER (ORDER BY b.created_at, b.id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS seats_before
        FROM public.shared_taxi_bookings b
        WHERE b.trip_id = v_trip.id AND b.status = 'confirmed'
      )
      UPDATE public.shared_taxi_bookings b
      SET amount =
        ROUND(v_trip.total_route_fare * o.seats_through / v_booked_seats, 2)
        - ROUND(v_trip.total_route_fare * COALESCE(o.seats_before, 0) / v_booked_seats, 2)
      FROM ordered_bookings o
      WHERE b.id = o.id;

      UPDATE public.shared_taxi_trips
      SET fare_per_seat = ROUND(v_final_rate, 2),
          fare_locked_seats = v_booked_seats,
          fare_locked_at = now()
      WHERE id = v_trip.id AND fare_locked_at IS NULL;
    ELSE
      UPDATE public.shared_taxi_trips
      SET fare_per_seat = 0,
          fare_locked_seats = 0,
          fare_locked_at = now()
      WHERE id = v_trip.id AND fare_locked_at IS NULL;
    END IF;

    v_finalized := v_finalized + 1;
  END LOOP;
  RETURN v_finalized;
END;
$function$;
REVOKE ALL ON FUNCTION public.finalize_due_sharing_trip_fares(uuid) FROM PUBLIC, anon, authenticated;

-- Disable legacy overloads so a client cannot bypass the route-total model.
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text) FROM PUBLIC, anon, authenticated;

DROP FUNCTION IF EXISTS public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid);

CREATE FUNCTION public.create_sharing_trip(
  p_vehicle_id uuid, p_pickup text, p_drop_location text, p_departure_at timestamptz,
  p_total_seats integer, p_total_route_fare numeric,
  p_pickup_latitude double precision, p_pickup_longitude double precision,
  p_drop_latitude double precision, p_drop_longitude double precision,
  p_pickup_place_id text, p_drop_place_id text,
  p_pickup_service_area_id uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
  v_trip_id uuid;
  v_vehicle_seats integer;
  v_area public.service_areas%ROWTYPE;
  v_cutoff timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN RAISE EXCEPTION 'Pickup and drop are required'; END IF;
  IF p_departure_at IS NULL OR p_departure_at < now() + interval '2 hours' THEN
    RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure';
  END IF;
  IF p_total_seats IS NULL OR p_total_seats <= 0 OR p_total_route_fare IS NULL OR p_total_route_fare <= 0 THEN
    RAISE EXCEPTION 'Total route fare and seat count must be positive';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.driver_profiles d
    WHERE d.user_id = auth.uid() AND d.verification_status = 'approved' AND d.online = true
      AND cardinality(COALESCE(d.service_areas, ARRAY[]::uuid[])) > 0
      AND (cardinality(COALESCE(d.admin_service_areas, ARRAY[]::uuid[])) = 0
        OR COALESCE(d.service_areas, ARRAY[]::uuid[]) <@ d.admin_service_areas)
  ) THEN RAISE EXCEPTION 'Only approved online drivers with saved Admin-authorized service areas can publish sharing trips'; END IF;

  SELECT sa.* INTO v_area
  FROM public.service_areas sa
  JOIN public.driver_profiles dp ON dp.user_id = auth.uid()
  WHERE sa.id = p_pickup_service_area_id AND sa.active = true
    AND sa.id = ANY(COALESCE(dp.service_areas, ARRAY[]::uuid[]))
    AND (cardinality(COALESCE(dp.admin_service_areas, ARRAY[]::uuid[])) = 0 OR sa.id = ANY(dp.admin_service_areas));
  IF NOT FOUND THEN RAISE EXCEPTION 'Sharing Trip का Pickup आपके Active और Admin-authorized Service Area में होना चाहिए।'; END IF;
  IF lower(trim(p_pickup)) NOT LIKE '%' || lower(v_area.locality) || '%' THEN
    RAISE EXCEPTION 'Pickup address चुनी हुई Locality (%) से मेल नहीं खाता।', v_area.locality;
  END IF;

  SELECT v.seats INTO v_vehicle_seats
  FROM public.vehicles v
  WHERE v.id = p_vehicle_id AND v.driver_id = auth.uid()
    AND v.active = true AND v.verification_status = 'approved'
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
  IF p_total_seats > v_vehicle_seats THEN RAISE EXCEPTION 'Seats exceed vehicle capacity'; END IF;

  v_cutoff := p_departure_at;
  INSERT INTO public.shared_taxi_trips(
    driver_id, vehicle_id, pickup, drop_location, departure_at,
    total_seats, available_seats, fare_per_seat, status,
    pickup_latitude, pickup_longitude, drop_latitude, drop_longitude,
    pickup_place_id, drop_place_id, pickup_service_area_id, pickup_district, pickup_locality,
    total_route_fare, fare_cutoff_at, fare_locked_at, fare_locked_seats
  ) VALUES (
    auth.uid(), p_vehicle_id, trim(p_pickup), trim(p_drop_location), p_departure_at,
    p_total_seats, p_total_seats, ROUND(p_total_route_fare / p_total_seats, 2), 'scheduled',
    p_pickup_latitude, p_pickup_longitude, p_drop_latitude, p_drop_longitude,
    p_pickup_place_id, p_drop_place_id, v_area.id, v_area.district, v_area.locality,
    ROUND(p_total_route_fare, 2), v_cutoff, NULL, NULL
  ) RETURNING id INTO v_trip_id;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (auth.uid(), 'sharing_trip_published', 'shared_taxi_trip', v_trip_id,
    jsonb_build_object('departure_at', p_departure_at, 'total_seats', p_total_seats,
      'total_route_fare', ROUND(p_total_route_fare, 2), 'fare_cutoff_at', v_cutoff,
      'pickup_service_area_id', v_area.id, 'pickup_district', v_area.district, 'pickup_locality', v_area.locality));
  RETURN v_trip_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.book_sharing_seats(p_trip_id uuid, p_seats integer)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_trip public.shared_taxi_trips%ROWTYPE;
  v_booking_id uuid;
  v_estimated_amount numeric;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_seats IS NULL OR p_seats <= 0 OR p_seats > 12 THEN RAISE EXCEPTION 'Select 1 to 12 seats'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()) THEN RAISE EXCEPTION 'Customer profile not found'; END IF;

  PERFORM public.finalize_due_sharing_trip_fares(p_trip_id);
  SELECT t.* INTO v_trip
  FROM public.shared_taxi_trips t
  JOIN public.driver_profiles dp ON dp.user_id = t.driver_id
  JOIN public.vehicles v ON v.id = t.vehicle_id AND v.driver_id = t.driver_id
  JOIN public.service_areas sa ON sa.id = t.pickup_service_area_id
  WHERE t.id = p_trip_id AND t.driver_id <> auth.uid()
    AND t.status = 'scheduled' AND t.fare_locked_at IS NULL
    AND t.fare_cutoff_at > now() AND t.departure_at > now()
    AND t.available_seats >= p_seats AND t.pickup_service_area_id IS NOT NULL
    AND sa.active = true AND dp.verification_status = 'approved' AND dp.online = true
    AND t.pickup_service_area_id = ANY(COALESCE(dp.service_areas, ARRAY[]::uuid[]))
    AND (cardinality(COALESCE(dp.admin_service_areas, ARRAY[]::uuid[])) = 0 OR t.pickup_service_area_id = ANY(dp.admin_service_areas))
    AND v.active = true AND v.verification_status = 'approved'
  FOR UPDATE OF t;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'यह Sharing Trip उपलब्ध नहीं है। Fare cutoff, Driver approval, Service Area, वाहन, समय या सीटों की उपलब्धता बदल गई हो सकती है।';
  END IF;

  UPDATE public.shared_taxi_trips
  SET available_seats = available_seats - p_seats
  WHERE id = v_trip.id AND status = 'scheduled' AND fare_locked_at IS NULL AND available_seats >= p_seats
  RETURNING * INTO v_trip;
  IF NOT FOUND THEN RAISE EXCEPTION 'चुनी हुई सीटें अभी उपलब्ध नहीं हैं। दोबारा सूची Refresh करें।'; END IF;

  v_estimated_amount := ROUND(v_trip.total_route_fare / v_trip.total_seats, 2) * p_seats;
  INSERT INTO public.shared_taxi_bookings(trip_id, customer_id, seats_booked, amount, status)
  VALUES (v_trip.id, auth.uid(), p_seats, v_estimated_amount, 'confirmed')
  RETURNING id INTO v_booking_id;

  INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
  VALUES (auth.uid(), 'sharing_seats_booked', 'shared_taxi_booking', v_booking_id,
    jsonb_build_object('trip_id', v_trip.id, 'seats', p_seats, 'provisional_amount', v_estimated_amount,
      'total_route_fare', v_trip.total_route_fare, 'fare_cutoff_at', v_trip.fare_cutoff_at,
      'available_seats_after_booking', v_trip.available_seats));
  RETURN v_booking_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.book_sharing_seats(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_seats(uuid, integer) TO authenticated;

DROP FUNCTION IF EXISTS public.customer_list_available_sharing_trips();
CREATE FUNCTION public.customer_list_available_sharing_trips()
RETURNS TABLE (
  id uuid, pickup text, drop_location text, departure_at timestamptz,
  total_seats integer, available_seats integer, fare_per_seat numeric,
  pickup_district text, pickup_locality text, total_route_fare numeric,
  fare_cutoff_at timestamptz, fare_locked_at timestamptz, booked_seats integer
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  PERFORM public.finalize_due_sharing_trip_fares(NULL);
  IF NOT EXISTS (SELECT 1 FROM public.platform_service_settings WHERE service_key = 'sharing_taxi' AND enabled = true) THEN RETURN; END IF;
  RETURN QUERY
  SELECT t.id, t.pickup, t.drop_location, t.departure_at, t.total_seats, t.available_seats,
    t.fare_per_seat, t.pickup_district, t.pickup_locality, t.total_route_fare,
    t.fare_cutoff_at, t.fare_locked_at,
    (t.total_seats - t.available_seats)::integer
  FROM public.shared_taxi_trips t
  JOIN public.driver_profiles dp ON dp.user_id = t.driver_id
  JOIN public.vehicles v ON v.id = t.vehicle_id AND v.driver_id = t.driver_id
  JOIN public.service_areas sa ON sa.id = t.pickup_service_area_id
  WHERE t.status = 'scheduled' AND t.available_seats > 0 AND t.fare_locked_at IS NULL
    AND t.departure_at > now() AND t.fare_cutoff_at > now()
    AND t.pickup_service_area_id IS NOT NULL AND sa.active = true
    AND dp.verification_status = 'approved' AND dp.online = true
    AND t.pickup_service_area_id = ANY(COALESCE(dp.service_areas, ARRAY[]::uuid[]))
    AND (cardinality(COALESCE(dp.admin_service_areas, ARRAY[]::uuid[])) = 0 OR t.pickup_service_area_id = ANY(dp.admin_service_areas))
    AND v.active = true AND v.verification_status = 'approved'
  ORDER BY t.departure_at ASC;
END;
$function$;
REVOKE ALL ON FUNCTION public.customer_list_available_sharing_trips() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_list_available_sharing_trips() TO authenticated;

DROP FUNCTION IF EXISTS public.driver_list_my_sharing_trips();
CREATE FUNCTION public.driver_list_my_sharing_trips()
RETURNS TABLE (
  trip_id uuid, pickup text, drop_location text, departure_at timestamptz,
  total_seats integer, available_seats integer, fare_per_seat numeric,
  trip_status text, confirmed_bookings bigint, booked_seats bigint,
  pickup_district text, pickup_locality text, cancelled_bookings bigint, cancelled_seats bigint,
  driver_cancellation_penalty numeric, driver_penalty_outstanding numeric, driver_cancellation_reason text,
  total_route_fare numeric, fare_cutoff_at timestamptz, fare_locked_at timestamptz, fare_locked_seats integer
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  PERFORM public.finalize_due_sharing_trip_fares(NULL);
  RETURN QUERY
  SELECT t.id, t.pickup, t.drop_location, t.departure_at, t.total_seats, t.available_seats,
    t.fare_per_seat, t.status,
    count(b.id) FILTER (WHERE b.status = 'confirmed'),
    COALESCE(sum(b.seats_booked) FILTER (WHERE b.status = 'confirmed'), 0),
    t.pickup_district, t.pickup_locality,
    count(b.id) FILTER (WHERE b.status = 'cancelled'),
    COALESCE(sum(b.seats_booked) FILTER (WHERE b.status = 'cancelled'), 0),
    t.driver_cancellation_penalty, t.driver_penalty_outstanding, t.driver_cancellation_reason,
    t.total_route_fare, t.fare_cutoff_at, t.fare_locked_at, t.fare_locked_seats
  FROM public.shared_taxi_trips t
  LEFT JOIN public.shared_taxi_bookings b ON b.trip_id = t.id
  WHERE t.driver_id = auth.uid()
  GROUP BY t.id ORDER BY t.departure_at DESC;
END;
$function$;
REVOKE ALL ON FUNCTION public.driver_list_my_sharing_trips() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_sharing_trips() TO authenticated;

DROP FUNCTION IF EXISTS public.get_my_sharing_bookings();
CREATE FUNCTION public.get_my_sharing_bookings()
RETURNS TABLE (
  booking_id uuid, trip_id uuid, pickup text, drop_location text, departure_at timestamptz,
  seats_booked integer, amount numeric, booking_status text, trip_status text, created_at timestamptz,
  driver_id uuid, pickup_district text, pickup_locality text,
  total_route_fare numeric, fare_per_seat numeric, fare_locked_at timestamptz, fare_cutoff_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  PERFORM public.finalize_due_sharing_trip_fares(NULL);
  RETURN QUERY
  SELECT b.id, b.trip_id, t.pickup, t.drop_location, t.departure_at,
    b.seats_booked, b.amount, b.status, t.status, b.created_at, t.driver_id,
    t.pickup_district, t.pickup_locality, t.total_route_fare, t.fare_per_seat,
    t.fare_locked_at, t.fare_cutoff_at
  FROM public.shared_taxi_bookings b
  JOIN public.shared_taxi_trips t ON t.id = b.trip_id
  WHERE b.customer_id = auth.uid()
  ORDER BY b.created_at DESC;
END;
$function$;
REVOKE ALL ON FUNCTION public.get_my_sharing_bookings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_sharing_bookings() TO authenticated;

-- Finalize fares automatically at the scheduled departure cutoff, even when no user has the app open.
DO $cron$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'devbhoomi-sharing-fare-cutoff-v220') THEN
    PERFORM cron.schedule(
      'devbhoomi-sharing-fare-cutoff-v220',
      '* * * * *',
      'SELECT public.finalize_due_sharing_trip_fares(NULL);'
    );
  END IF;
END;
$cron$;

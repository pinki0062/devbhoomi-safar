-- Additive sharing round-trip publication: two independently bookable departures.
-- Reuses existing fare, approval, seat-inventory and service-area RPCs.
CREATE TABLE IF NOT EXISTS private.sharing_round_trip_pairs (
  outbound_trip_id uuid PRIMARY KEY REFERENCES public.shared_taxi_trips(id),
  return_trip_id uuid NOT NULL UNIQUE REFERENCES public.shared_taxi_trips(id),
  outbound_duration_minutes integer NOT NULL CHECK (outbound_duration_minutes BETWEEN 1 AND 2880),
  return_duration_minutes integer NOT NULL CHECK (return_duration_minutes BETWEEN 1 AND 2880),
  CHECK (outbound_trip_id <> return_trip_id)
);
ALTER TABLE private.sharing_round_trip_pairs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.sharing_round_trip_pairs FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.publish_sharing_round_trip(
  p_vehicle_id uuid, p_pickup text, p_drop text, p_outbound_at timestamptz,
  p_return_at timestamptz, p_total_seats integer, p_outbound_distance numeric,
  p_return_distance numeric, p_outbound_minutes integer, p_return_minutes integer,
  p_pickup_lat double precision, p_pickup_lng double precision,
  p_drop_lat double precision, p_drop_lng double precision,
  p_pickup_place text, p_drop_place text, p_outbound_area uuid, p_return_area uuid
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_out uuid; v_return uuid; v_driver uuid := auth.uid();
BEGIN
  IF v_driver IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_outbound_at IS NULL OR p_return_at IS NULL OR p_outbound_minutes IS NULL
     OR p_return_minutes IS NULL OR p_outbound_minutes NOT BETWEEN 1 AND 2880
     OR p_return_minutes NOT BETWEEN 1 AND 2880
     OR p_outbound_at < now() + interval '2 hours'
     OR p_return_at < p_outbound_at + make_interval(mins=>p_outbound_minutes) THEN
    RAISE EXCEPTION 'Return departure must be after the verified outbound journey';
  END IF;
  IF p_outbound_area IS NULL OR p_return_area IS NULL THEN
    RAISE EXCEPTION 'Both pickup service areas must be verified';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.vehicles
    WHERE id=p_vehicle_id AND driver_id=v_driver AND active AND verification_status='approved'
    AND rc_capacity_verified FOR UPDATE) THEN RAISE EXCEPTION 'Approved own vehicle required'; END IF;
  -- Serialize publication for this driver, including ordinary departures.
  PERFORM pg_advisory_xact_lock(hashtextextended(v_driver::text, 913));
  IF EXISTS (
    SELECT 1 FROM public.shared_taxi_trips t
    WHERE (t.driver_id=v_driver OR t.vehicle_id=p_vehicle_id)
      AND t.status IN ('scheduled','started')
      AND (t.status='started' OR t.departure_at BETWEEN p_outbound_at AND
        p_return_at + make_interval(mins=>p_return_minutes))
  ) THEN RAISE EXCEPTION 'An existing Sharing departure conflicts with this round trip'; END IF;
  v_out := public.create_sharing_trip_from_approved_seat_layout(
    p_vehicle_id,p_pickup,p_drop,p_outbound_at,p_total_seats,p_outbound_distance,
    p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup_place,p_drop_place,p_outbound_area);
  v_return := public.create_sharing_trip_from_approved_seat_layout(
    p_vehicle_id,p_drop,p_pickup,p_return_at,p_total_seats,p_return_distance,
    p_drop_lat,p_drop_lng,p_pickup_lat,p_pickup_lng,p_drop_place,p_pickup_place,p_return_area);
  INSERT INTO private.sharing_round_trip_pairs VALUES(v_out,v_return,p_outbound_minutes,p_return_minutes);
  RETURN jsonb_build_object('outbound_trip_id',v_out,'return_trip_id',v_return);
END $$;
REVOKE ALL ON FUNCTION private.publish_sharing_round_trip(uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.publish_sharing_round_trip(uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.publish_sharing_round_trip(
  p_vehicle_id uuid, p_pickup text, p_drop text, p_outbound_at timestamptz,
  p_return_at timestamptz, p_total_seats integer, p_outbound_distance numeric,
  p_return_distance numeric, p_outbound_minutes integer, p_return_minutes integer,
  p_pickup_lat double precision, p_pickup_lng double precision,
  p_drop_lat double precision, p_drop_lng double precision,
  p_pickup_place text, p_drop_place text, p_outbound_area uuid, p_return_area uuid
) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$
  SELECT private.publish_sharing_round_trip($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)
$$;
REVOKE ALL ON FUNCTION public.publish_sharing_round_trip(uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.publish_sharing_round_trip(uuid,text,text,timestamptz,timestamptz,integer,numeric,numeric,integer,integer,double precision,double precision,double precision,double precision,text,text,uuid,uuid) TO authenticated;

-- A normal later departure must not overlap a linked round-trip window.
CREATE OR REPLACE FUNCTION private.guard_sharing_round_trip_departure() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(NEW.driver_id::text,913));
  IF EXISTS (
    SELECT 1 FROM private.sharing_round_trip_pairs p
    JOIN public.shared_taxi_trips o ON o.id=p.outbound_trip_id
    JOIN public.shared_taxi_trips r ON r.id=p.return_trip_id
    WHERE (o.driver_id=NEW.driver_id OR o.vehicle_id=NEW.vehicle_id)
      AND (o.status IN ('scheduled','started') OR r.status IN ('scheduled','started'))
      AND NEW.departure_at >= o.departure_at
      AND NEW.departure_at < r.departure_at+make_interval(mins=>p.return_duration_minutes)
  ) THEN RAISE EXCEPTION 'Departure conflicts with a published Sharing round trip'; END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION private.guard_sharing_round_trip_departure() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER sharing_round_trip_departure_guard BEFORE INSERT ON public.shared_taxi_trips
FOR EACH ROW EXECUTE FUNCTION private.guard_sharing_round_trip_departure();

-- Return only pairs whose two legs are currently displayed by the existing customer RPC.
-- A return-only passenger still sees the return leg in the unchanged one-way result.
CREATE OR REPLACE FUNCTION private.list_available_sharing_round_trips() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  WITH trips AS MATERIALIZED (SELECT * FROM public.customer_list_available_sharing_trips())
  SELECT coalesce(jsonb_agg(jsonb_build_object('outbound',to_jsonb(o),'return',to_jsonb(r)) ORDER BY o.departure_at),'[]'::jsonb)
  INTO v_result FROM private.sharing_round_trip_pairs p
  JOIN trips o ON o.id=p.outbound_trip_id JOIN trips r ON r.id=p.return_trip_id;
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION private.list_available_sharing_round_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.list_available_sharing_round_trips() TO authenticated;
CREATE OR REPLACE FUNCTION public.list_available_sharing_round_trips() RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$ SELECT private.list_available_sharing_round_trips() $$;
REVOKE ALL ON FUNCTION public.list_available_sharing_round_trips() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.list_available_sharing_round_trips() TO authenticated;

CREATE OR REPLACE FUNCTION private.list_my_sharing_round_trip_links() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_result jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('outbound_trip_id',o.id,'return_trip_id',r.id,
    'outbound_at',o.departure_at,'return_at',r.departure_at)),'[]'::jsonb) INTO v_result
  FROM private.sharing_round_trip_pairs p
  JOIN public.shared_taxi_trips o ON o.id=p.outbound_trip_id
  JOIN public.shared_taxi_trips r ON r.id=p.return_trip_id
  WHERE o.driver_id=auth.uid() AND r.driver_id=auth.uid();
  RETURN v_result;
END $$;
REVOKE ALL ON FUNCTION private.list_my_sharing_round_trip_links() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.list_my_sharing_round_trip_links() TO authenticated;
CREATE OR REPLACE FUNCTION public.list_my_sharing_round_trip_links() RETURNS jsonb
LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$ SELECT private.list_my_sharing_round_trip_links() $$;
REVOKE ALL ON FUNCTION public.list_my_sharing_round_trip_links() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.list_my_sharing_round_trip_links() TO authenticated;

-- Reserve both legs together; any failure rolls back both seat requests and passenger rows.
CREATE OR REPLACE FUNCTION private.book_sharing_round_trip(
  p_outbound_id uuid, p_return_id uuid, p_outbound_seats text[], p_return_seats text[],
  p_passengers jsonb, p_pickup_option text, p_home_pickup_address text, p_home_pickup_distance numeric
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_out uuid; v_return uuid; v_return_passengers jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM private.sharing_round_trip_pairs
    WHERE outbound_trip_id=p_outbound_id AND return_trip_id=p_return_id) THEN
    RAISE EXCEPTION 'Published round-trip pair not found'; END IF;
  IF coalesce(cardinality(p_outbound_seats),0)<1 OR cardinality(p_outbound_seats) IS DISTINCT FROM cardinality(p_return_seats) THEN
    RAISE EXCEPTION 'Select the same number of seats in both directions'; END IF;
  IF jsonb_typeof(p_passengers) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Passenger details required'; END IF;
  SELECT jsonb_agg(x.p || jsonb_build_object('seat_code',p_return_seats[array_position(p_outbound_seats,x.p->>'seat_code')]) ORDER BY x.ord)
  INTO v_return_passengers FROM jsonb_array_elements(p_passengers) WITH ORDINALITY AS x(p,ord);
  v_out:=public.book_sharing_seat_numbers_with_passengers(p_outbound_id,p_outbound_seats,p_passengers,
    p_pickup_option,p_home_pickup_address,p_home_pickup_distance);
  v_return:=public.book_sharing_seat_numbers_with_passengers(p_return_id,p_return_seats,v_return_passengers,'self',NULL,NULL);
  RETURN jsonb_build_object('outbound_booking_id',v_out,'return_booking_id',v_return);
END $$;
REVOKE ALL ON FUNCTION private.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) TO authenticated;
CREATE OR REPLACE FUNCTION public.book_sharing_round_trip(
  p_outbound_id uuid, p_return_id uuid, p_outbound_seats text[], p_return_seats text[],
  p_passengers jsonb, p_pickup_option text, p_home_pickup_address text, p_home_pickup_distance numeric
) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path TO '' AS $$
  SELECT private.book_sharing_round_trip($1,$2,$3,$4,$5,$6,$7,$8)
$$;
REVOKE ALL ON FUNCTION public.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.book_sharing_round_trip(uuid,uuid,text[],text[],jsonb,text,text,numeric) TO authenticated;

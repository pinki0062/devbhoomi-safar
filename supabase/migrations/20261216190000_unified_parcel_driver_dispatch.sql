-- Unified Personal/Sharing parcel dispatch queue (additive foundation).
ALTER TABLE public.parcel_bookings
  ADD COLUMN IF NOT EXISTS assigned_driver_id uuid,
  ADD COLUMN IF NOT EXISTS assigned_vehicle_id uuid,
  ADD COLUMN IF NOT EXISTS assigned_route_type text,
  ADD COLUMN IF NOT EXISTS assigned_route_id uuid;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='parcel_bookings_assigned_route_type_check') THEN
    ALTER TABLE public.parcel_bookings ADD CONSTRAINT parcel_bookings_assigned_route_type_check
      CHECK (assigned_route_type IS NULL OR assigned_route_type IN ('personal','sharing'));
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.parcel_driver_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parcel_booking_id uuid NOT NULL REFERENCES public.parcel_bookings(id) ON DELETE CASCADE,
  candidate_order integer NOT NULL CHECK (candidate_order > 0),
  driver_id uuid NOT NULL,
  vehicle_id uuid NOT NULL REFERENCES public.vehicles(id),
  source_type text NOT NULL CHECK (source_type IN ('personal','sharing')),
  source_id uuid NOT NULL,
  departure_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'queued' CHECK (status IN ('queued','offered','accepted','rejected','skipped')),
  responded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(parcel_booking_id,candidate_order),
  UNIQUE(parcel_booking_id,source_type,source_id)
);
CREATE INDEX IF NOT EXISTS parcel_driver_requests_driver_status_idx
  ON public.parcel_driver_requests(driver_id,status,departure_at);
CREATE INDEX IF NOT EXISTS parcel_driver_requests_booking_order_idx
  ON public.parcel_driver_requests(parcel_booking_id,candidate_order);

ALTER TABLE public.parcel_driver_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.parcel_driver_requests FROM anon, authenticated;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.parcel_driver_requests TO service_role;

CREATE OR REPLACE FUNCTION public.customer_start_parcel_driver_requests(
  p_booking_id uuid, p_source_type text, p_source_id uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_booking public.parcel_bookings%ROWTYPE; v_selected record; v_count integer; v_first record;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_source_type NOT IN ('personal','sharing') OR p_source_id IS NULL THEN RAISE EXCEPTION 'Invalid selected Outstation vehicle'; END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings
    WHERE id=p_booking_id AND customer_id=auth.uid() FOR UPDATE;
  IF NOT FOUND OR v_booking.status<>'pending' THEN RAISE EXCEPTION 'Pending Parcel booking not found'; END IF;
  IF v_booking.pickup_latitude IS NULL OR v_booking.pickup_longitude IS NULL
     OR v_booking.drop_latitude IS NULL OR v_booking.drop_longitude IS NULL THEN
    RAISE EXCEPTION 'Mapped Pickup and Drop coordinates are required';
  END IF;
  IF EXISTS(SELECT 1 FROM public.parcel_driver_requests WHERE parcel_booking_id=p_booking_id) THEN
    RAISE EXCEPTION 'Driver requests already created for this Parcel';
  END IF;
  SELECT * INTO v_selected FROM public.customer_list_available_parcel_routes(
    v_booking.pickup_latitude,v_booking.pickup_longitude,
    v_booking.drop_latitude,v_booking.drop_longitude,
    coalesce((v_booking.parcel_details->>'pickup_date')::date::timestamptz,now()+interval '1 day')
  ) r WHERE r.source_type=p_source_type AND r.source_id=p_source_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Selected Outstation vehicle is no longer eligible'; END IF;

  INSERT INTO public.parcel_driver_requests(
    parcel_booking_id,candidate_order,driver_id,vehicle_id,source_type,source_id,departure_at,status
  )
  SELECT p_booking_id,row_number() OVER (ORDER BY (r.source_type=p_source_type AND r.source_id=p_source_id) DESC,
       r.departure_at,r.pickup_deviation_km+r.drop_deviation_km),
       r.driver_id,r.vehicle_id,r.source_type,r.source_id,r.departure_at,
       CASE WHEN row_number() OVER (ORDER BY (r.source_type=p_source_type AND r.source_id=p_source_id) DESC,
         r.departure_at,r.pickup_deviation_km+r.drop_deviation_km)=1 THEN 'offered' ELSE 'queued' END
  FROM public.customer_list_available_parcel_routes(
    v_booking.pickup_latitude,v_booking.pickup_longitude,
    v_booking.drop_latitude,v_booking.drop_longitude,
    coalesce((v_booking.parcel_details->>'pickup_date')::date::timestamptz,now()+interval '1 day')
  ) r;
  SELECT * INTO v_first FROM public.parcel_driver_requests
    WHERE parcel_booking_id=p_booking_id AND status='offered' ORDER BY candidate_order LIMIT 1;
  IF v_first.id IS NULL THEN RAISE EXCEPTION 'No eligible drivers found'; END IF;
  INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  VALUES(v_first.driver_id,'New Parcel request','A customer has requested parcel delivery on your Outstation route.',
    'parcel_booking',p_booking_id,jsonb_build_object('request_id',v_first.id,'source_type',v_first.source_type));
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN jsonb_build_object('booking_id',p_booking_id,'requests_created',
    (SELECT count(*) FROM public.parcel_driver_requests WHERE parcel_booking_id=p_booking_id),
    'offered_driver_id',v_first.driver_id);
END $$;

CREATE OR REPLACE FUNCTION public.driver_respond_parcel_request(p_request_id uuid,p_decision text)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
DECLARE v_req public.parcel_driver_requests%ROWTYPE; v_next public.parcel_driver_requests%ROWTYPE;
        v_booking public.parcel_bookings%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_decision NOT IN ('accept','reject') THEN RAISE EXCEPTION 'Decision must be accept or reject'; END IF;
  SELECT * INTO v_req FROM public.parcel_driver_requests
    WHERE id=p_request_id AND driver_id=auth.uid() FOR UPDATE;
  IF NOT FOUND OR v_req.status<>'offered' THEN RAISE EXCEPTION 'Active Parcel request not found'; END IF;
  SELECT * INTO v_booking FROM public.parcel_bookings WHERE id=v_req.parcel_booking_id FOR UPDATE;
  IF NOT FOUND OR v_booking.status NOT IN ('pending','quoted') THEN RAISE EXCEPTION 'Parcel is no longer awaiting a driver'; END IF;
  IF p_decision='accept' THEN
    UPDATE public.parcel_driver_requests SET status='accepted',responded_at=now() WHERE id=v_req.id;
    UPDATE public.parcel_bookings SET assigned_driver_id=v_req.driver_id,
      assigned_vehicle_id=v_req.vehicle_id,assigned_route_type=v_req.source_type,
      assigned_route_id=v_req.source_id,
      shared_trip_id=CASE WHEN v_req.source_type='sharing' THEN v_req.source_id ELSE NULL END
      WHERE id=v_req.parcel_booking_id;
    UPDATE public.parcel_driver_requests SET status='skipped',responded_at=now()
      WHERE parcel_booking_id=v_req.parcel_booking_id AND id<>v_req.id AND status IN ('queued','offered');
    RETURN jsonb_build_object('ok',true,'decision','accepted','booking_id',v_req.parcel_booking_id);
  END IF;
  UPDATE public.parcel_driver_requests SET status='rejected',responded_at=now() WHERE id=v_req.id;
  SELECT * INTO v_next FROM public.parcel_driver_requests
    WHERE parcel_booking_id=v_req.parcel_booking_id AND status='queued'
    ORDER BY candidate_order LIMIT 1 FOR UPDATE;
  IF FOUND THEN
    UPDATE public.parcel_driver_requests SET status='offered' WHERE id=v_next.id;
    INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata)
    VALUES(v_next.driver_id,'New Parcel request','Another driver declined; this Parcel request is now offered to you.',
      'parcel_booking',v_req.parcel_booking_id,jsonb_build_object('request_id',v_next.id,'source_type',v_next.source_type));
    RETURN jsonb_build_object('ok',true,'decision','rejected','next_driver_notified',true);
  END IF;
  UPDATE public.parcel_bookings SET assigned_driver_id=NULL,assigned_vehicle_id=NULL,
    assigned_route_type=NULL,assigned_route_id=NULL,shared_trip_id=NULL
    WHERE id=v_req.parcel_booking_id;
  RETURN jsonb_build_object('ok',true,'decision','rejected','next_driver_notified',false,'queue_exhausted',true);
END $$;

CREATE OR REPLACE FUNCTION public.driver_list_my_parcel_requests()
RETURNS TABLE(request_id uuid,parcel_booking_id uuid,candidate_order integer,source_type text,
  source_id uuid,departure_at timestamptz,pickup text,drop_location text,parcel_details jsonb,created_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public','private','pg_temp'
AS $$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=auth.uid() AND verification_status='approved')
 THEN RAISE EXCEPTION 'Approved driver profile required'; END IF;
 RETURN QUERY SELECT q.id,q.parcel_booking_id,q.candidate_order,q.source_type,q.source_id,q.departure_at,
   b.pickup,b.drop_location,b.parcel_details,b.created_at
 FROM public.parcel_driver_requests q JOIN public.parcel_bookings b ON b.id=q.parcel_booking_id
 WHERE q.driver_id=auth.uid() AND q.status='offered' AND b.status IN ('pending','quoted')
 ORDER BY q.created_at;
END $$;

REVOKE ALL ON FUNCTION public.customer_start_parcel_driver_requests(uuid,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_start_parcel_driver_requests(uuid,text,uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_respond_parcel_request(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_respond_parcel_request(uuid,text) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_list_my_parcel_requests() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_list_my_parcel_requests() TO authenticated;

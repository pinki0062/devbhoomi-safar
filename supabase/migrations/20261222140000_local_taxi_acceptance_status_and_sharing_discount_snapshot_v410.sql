-- v410: Correct the Driver acceptance status read-only RPC and retain
-- Sharing Trip original/discount/final fare details for transparent display.

-- A STABLE function cannot lock rows with FOR SHARE. This status reader is
-- read-only and does not need a row lock.
DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_get_my_local_taxi_acceptance_status(uuid)'::regprocedure) INTO v_def;
  v_def:=replace(v_def,'STABLE','VOLATILE');
  v_def:=replace(v_def,' FOR SHARE','');
  IF position('FOR SHARE' in v_def)>0 THEN RAISE EXCEPTION 'Could not remove row lock from status reader'; END IF;
  EXECUTE v_def;
END $$;

ALTER TABLE public.shared_taxi_trips
  ADD COLUMN IF NOT EXISTS original_route_fare numeric,
  ADD COLUMN IF NOT EXISTS discount_percent numeric NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS discount_amount numeric NOT NULL DEFAULT 0;

-- Persist the same discounted route breakdown that was used to calculate
-- the fare per seat, so the customer and Driver can see the exact fare basis.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) INTO v_def;
  v_old := 'pickup_district, pickup_locality, total_route_fare,' || chr(10) ||
    '    fare_cutoff_at, fare_locked_at, fare_locked_seats';
  v_new := 'pickup_district, pickup_locality, total_route_fare, original_route_fare, discount_percent, discount_amount,' || chr(10) ||
    '    fare_cutoff_at, fare_locked_at, fare_locked_seats';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing fare snapshot insert columns not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'v_area.district, v_area.locality, v_total_route_fare,' || chr(10) ||
    '    v_cutoff, NULL, NULL';
  v_new := 'v_area.district, v_area.locality, v_total_route_fare, v_original_route_fare, v_discount_percent, v_discount_amount,' || chr(10) ||
    '    v_cutoff, NULL, NULL';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing fare snapshot insert values not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '''minimum_fare'', v_min,' || chr(10) ||
    '      ''total_route_fare'', v_total_route_fare,';
  v_new := '''minimum_fare'', v_min,' || chr(10) ||
    '      ''original_route_fare'',v_original_route_fare,' || chr(10) ||
    '      ''discount_percent'',v_discount_percent,' || chr(10) ||
    '      ''discount_amount'',v_discount_amount,' || chr(10) ||
    '      ''total_route_fare'', v_total_route_fare,';
  IF position(v_old in v_def)>0 THEN v_def:=replace(v_def,v_old,v_new); END IF;
  EXECUTE v_def;
END $$;

-- Record a security/audit event whenever the actual Driver fare differs and
-- Customer consent is requested.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_old := '          ''confirmation_expires_at'',now()+interval ''2 minutes''));' || chr(10) ||
    '      RETURN true;';
  v_new := '          ''confirmation_expires_at'',now()+interval ''2 minutes''));' || chr(10) ||
    '      INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)' || chr(10) ||
    '      VALUES(v_driver_id,''local_taxi_fare_confirmation_requested'',''booking'',p_booking_id,' ||
    '        jsonb_build_object(''proposed_fare'',v_local_total,''fare_key'',v_fare_key,''terrain'',v_local_terrain));' || chr(10) ||
    '      RETURN true;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Fare confirmation audit anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;


-- Expose the saved Sharing fare breakdown to Customer listing RPC.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.customer_list_available_sharing_trips()'::regprocedure) INTO v_def;
  v_old := 'pickup_locality text, total_route_fare numeric,' || chr(10) ||
    '  fare_cutoff_at timestamptz, fare_locked_at timestamptz, booked_seats integer';
  v_new := 'pickup_locality text, total_route_fare numeric, original_route_fare numeric,' || chr(10) ||
    '  discount_percent numeric, discount_amount numeric,' || chr(10) ||
    '  fare_cutoff_at timestamptz, fare_locked_at timestamptz, booked_seats integer';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing customer RPC return columns anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 't.fare_per_seat, t.pickup_district, t.pickup_locality, t.total_route_fare,' || chr(10) ||
    '    t.fare_cutoff_at, t.fare_locked_at,';
  v_new := 't.fare_per_seat, t.pickup_district, t.pickup_locality, t.total_route_fare,' || chr(10) ||
    '    t.original_route_fare, t.discount_percent, t.discount_amount,' || chr(10) ||
    '    t.fare_cutoff_at, t.fare_locked_at,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing customer RPC select anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  DROP FUNCTION public.customer_list_available_sharing_trips();
  EXECUTE v_def;
  REVOKE ALL ON FUNCTION public.customer_list_available_sharing_trips() FROM PUBLIC,anon;
  GRANT EXECUTE ON FUNCTION public.customer_list_available_sharing_trips() TO authenticated;
END $$;

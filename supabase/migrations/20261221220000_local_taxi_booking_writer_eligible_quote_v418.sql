-- v418: Booking writer must use the same strict Local Taxi estimate RPC
-- exposed to the Customer. This preserves the nearest eligible Driver's
-- RTO class, verified district, subscription and active-vehicle checks.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef(
    'public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure
  ) INTO v_def;
  v_old := 'public.customer_quote_nearest_driver_taxi_fare(';
  v_new := 'public.customer_quote_nearest_local_taxi_driver_fare(';
  IF position(v_old in v_def)=0 THEN
    RAISE EXCEPTION 'Local Taxi RTO quote call not found; v418 stopped safely';
  END IF;
  v_def := replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- v394: Reject NULL route coordinates in Personal Outstation matching.
DO $$
DECLARE v_def text;
BEGIN
 SELECT pg_get_functiondef('public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamptz,text)'::regprocedure) INTO v_def;
 v_def:=replace(v_def,'IF p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180',
  'IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180');
 IF position('p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL' in v_def)=0 THEN RAISE EXCEPTION 'Could not harden route quote coordinate validation'; END IF;
 EXECUTE v_def;
END $$;

-- v390: Enforce Admin platform ON/OFF switches server-side for Local and
-- Personal Outstation taxi booking creation. This prevents stale clients or
-- direct RPC calls from bypassing the customer Home Page visibility controls.
DO $$
DECLARE v_def text;
DECLARE v_old text := 'PERFORM set_config(''request.jwt.claim.sub'', p_customer_id::text, true);';
DECLARE v_new text := $insert$
  IF NOT EXISTS (
    SELECT 1 FROM public.platform_service_settings ps
    WHERE ps.service_key = CASE WHEN p_booking_type='local' THEN 'local_taxi' ELSE 'outstation_taxi' END
      AND ps.enabled=true
  ) THEN
    RAISE EXCEPTION '%', COALESCE((
      SELECT NULLIF(ps.customer_message,'')
      FROM public.platform_service_settings ps
      WHERE ps.service_key = CASE WHEN p_booking_type='local' THEN 'local_taxi' ELSE 'outstation_taxi' END
    ), 'यह सेवा अभी Admin द्वारा बंद है।');
  END IF;
  PERFORM set_config('request.jwt.claim.sub', p_customer_id::text, true);
$insert$;
BEGIN
  SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure) INTO v_def;
  IF position('public.platform_service_settings ps' in v_def)=0 THEN
    v_def := replace(v_def, v_old, v_new);
    IF position('public.platform_service_settings ps' in v_def)=0 THEN
      RAISE EXCEPTION 'Could not add platform service enforcement to booking RPC';
    END IF;
    EXECUTE v_def;
  END IF;
END $$;

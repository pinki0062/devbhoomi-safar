-- v409: Admin-controlled percentage discount for every Fare Rule.
-- Original fare, discount amount and final payable are returned by server quotes.

ALTER TABLE public.fare_rules
  ADD COLUMN IF NOT EXISTS discount_percent numeric NOT NULL DEFAULT 0;
ALTER TABLE public.fare_rules
  DROP CONSTRAINT IF EXISTS fare_rules_discount_percent_check;
ALTER TABLE public.fare_rules
  ADD CONSTRAINT fare_rules_discount_percent_check
  CHECK (discount_percent>=0 AND discount_percent<=100);

-- Add a v3 Admin write RPC while preserving v2 for older app builds.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.admin_save_fare_rule_v2(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean)'::regprocedure)
    INTO v_def;
  v_def:=replace(v_def,'admin_save_fare_rule_v2(','admin_save_fare_rule_v3(');
  v_old := ' p_active boolean' || chr(10) || ') RETURNS uuid';
  v_new := ' p_active boolean,' || chr(10) || ' p_discount_percent numeric' || chr(10) || ') RETURNS uuid';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin fare v3 signature anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'OR p_night_surcharge_percent IS NULL OR p_included_km IS NULL OR p_included_fare IS NULL';
  v_new := v_old || ' OR p_discount_percent IS NULL';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin discount null-validation anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'OR p_night_surcharge_percent<0 OR p_night_surcharge_percent>300';
  v_new := v_old || ' OR p_discount_percent<0 OR p_discount_percent>100';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin discount bounds anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'OR p_night_surcharge_percent=''NaN''::numeric';
  v_new := v_old || ' OR p_discount_percent=''NaN''::numeric';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin discount NaN anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'night_rate,night_surcharge_percent,included_km,included_fare,active_from,active';
  v_new := 'night_rate,night_surcharge_percent,included_km,included_fare,discount_percent,active_from,active';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin fare insert columns anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'p_waiting_rate,p_night_rate,p_night_surcharge_percent,p_included_km,p_included_fare,' || chr(10) ||
    '   coalesce(p_active_from,now()),coalesce(p_active,true)';
  v_new := 'p_waiting_rate,p_night_rate,p_night_surcharge_percent,p_included_km,p_included_fare,p_discount_percent,' || chr(10) ||
    '   coalesce(p_active_from,now()),coalesce(p_active,true)';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin fare insert values anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := 'included_fare=p_included_fare,' || chr(10) || '      active_from=coalesce(p_active_from,now()),';
  v_new := 'included_fare=p_included_fare,' || chr(10) ||
    '      discount_percent=p_discount_percent,' || chr(10) ||
    '      active_from=coalesce(p_active_from,now()),';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin fare update anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '''included_km'',p_included_km,''included_fare'',p_included_fare,''active'',p_active';
  v_new := '''included_km'',p_included_km,''included_fare'',p_included_fare,''discount_percent'',p_discount_percent,''active'',p_active';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Admin fare audit anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

REVOKE ALL ON FUNCTION public.admin_save_fare_rule_v3(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule_v3(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric) TO authenticated;

-- Generic Local Scooter/Bike/Auto and other category fare calculator.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric)'::regprocedure) INTO v_def;
  v_old := '  v_total numeric;' || chr(10);
  v_new := v_old || '  v_original_total numeric;' || chr(10) || '  v_discount_amount numeric;' || chr(10);
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Generic quote discount declarations not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '  v_total := greatest(v_rule.minimum_fare, v_subtotal + v_gst) + v_waiting + v_night_charge' || chr(10) ||
    '           + coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);';
  v_new := '  v_original_total := greatest(v_rule.minimum_fare, v_subtotal + v_gst) + v_waiting + v_night_charge' || chr(10) ||
    '           + coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);' || chr(10) ||
    '  v_discount_amount := round(v_original_total * v_rule.discount_percent / 100,2);' || chr(10) ||
    '  v_total := greatest(v_rule.minimum_fare,round(v_original_total-v_discount_amount,2));' || chr(10) ||
    '  v_discount_amount := round(v_original_total-v_total,2);';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Generic quote discount calculation anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '''subtotal'',round(v_subtotal,2),''total_fare'',round(v_total,2),''fare_rule_id'',v_rule.id';
  v_new := '''subtotal'',round(v_subtotal,2),''original_fare'',round(v_original_total,2),''discount_percent'',v_rule.discount_percent,' ||
    '''discount_amount'',v_discount_amount,''total_fare'',round(v_total,2),''fare_rule_id'',v_rule.id';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Generic quote JSON anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- Nearest approved Driver Local Car / Personal quote uses the same discount.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.customer_quote_nearest_driver_taxi_fare(double precision,double precision,text,text,numeric,text)'::regprocedure) INTO v_def;
  v_old := 'v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,p.updated_at';
  v_new := 'v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent,p.updated_at';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Nearest Driver fare rule select anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '''total_fare'',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),';
  v_new := '''original_fare'',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),' ||
    '''discount_percent'',v_driver.discount_percent,' ||
    '''discount_amount'',round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))-greatest(v_driver.minimum_fare,round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))*(1-v_driver.discount_percent/100),2)),2),' ||
    '''total_fare'',greatest(v_driver.minimum_fare,round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))*(1-v_driver.discount_percent/100),2)),';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Nearest Driver quote JSON anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

-- Sharing Trip's total route fare and per-seat fare use the same Admin discount.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) INTO v_def;
  v_old := '  v_min numeric;' || chr(10) || '  v_total_route_fare numeric;';
  v_new := '  v_min numeric;' || chr(10) ||
    '  v_discount_percent numeric := 0;' || chr(10) ||
    '  v_original_route_fare numeric;' || chr(10) ||
    '  v_discount_amount numeric;' || chr(10) ||
    '  v_total_route_fare numeric;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing discount declaration anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := 'SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare' || chr(10) ||
    '  INTO v_fare_rule_id, v_rate, v_base, v_min';
  v_new := 'SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare, fr.discount_percent' || chr(10) ||
    '  INTO v_fare_rule_id, v_rate, v_base, v_min, v_discount_percent';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing fare rule select anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '  v_total_route_fare := greatest(' || chr(10) ||
    '    v_min,' || chr(10) ||
    '    v_base + (p_distance_km * v_rate),' || chr(10) ||
    '    CASE' || chr(10) ||
    '      WHEN lower(v_area.area_type)=''hilly''' || chr(10) ||
    '       AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9' || chr(10) ||
    '      THEN 2800::numeric' || chr(10) ||
    '      ELSE 0::numeric' || chr(10) ||
    '    END' || chr(10) ||
    '  );';
  v_new := '  v_original_route_fare := greatest(' || chr(10) ||
    '    v_min,' || chr(10) ||
    '    v_base + (p_distance_km * v_rate),' || chr(10) ||
    '    CASE' || chr(10) ||
    '      WHEN lower(v_area.area_type)=''hilly''' || chr(10) ||
    '       AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9' || chr(10) ||
    '      THEN 2800::numeric' || chr(10) ||
    '      ELSE 0::numeric' || chr(10) ||
    '    END' || chr(10) ||
    '  );' || chr(10) ||
    '  v_discount_amount := round(v_original_route_fare * v_discount_percent / 100,2);' || chr(10) ||
    '  v_total_route_fare := greatest(v_min,CASE WHEN lower(v_area.area_type)=''hilly'' AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9 THEN 2800::numeric ELSE 0::numeric END,round(v_original_route_fare-v_discount_amount,2));' || chr(10) ||
    '  v_discount_amount := round(v_original_route_fare-v_total_route_fare,2);';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing fare calculation anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '''minimum_fare'', v_min,''total_route_fare'', v_total_route_fare,';
  v_new := '''minimum_fare'', v_min,''original_route_fare'',v_original_route_fare,''discount_percent'',v_discount_percent,''discount_amount'',v_discount_amount,''total_route_fare'', v_total_route_fare,';
  IF position(v_old in v_def)>0 THEN v_def:=replace(v_def,v_old,v_new); END IF;
  EXECUTE v_def;
END $$;

-- Driver-accepted Local Car fare is discounted from the actual vehicle's RTO rule.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_old := '  v_local_minimum numeric;';
  v_new := v_old || chr(10) ||
    '  v_local_discount_percent numeric := 0;' || chr(10) ||
    '  v_local_original numeric;' || chr(10) ||
    '  v_local_discount_amount numeric;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local accepted fare discount declarations not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := 'SELECT fr.per_km,fr.base_fare,fr.minimum_fare' || chr(10) ||
    '      INTO v_local_rate,v_local_base,v_local_minimum';
  v_new := 'SELECT fr.per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent' || chr(10) ||
    '      INTO v_local_rate,v_local_base,v_local_minimum,v_local_discount_percent';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local accepted fare rule select anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '    v_local_total := round(greatest(v_local_minimum,v_local_base+(coalesce(v_booking_distance_km,0)*v_local_rate)),2);';
  v_new := '    v_local_original := round(greatest(v_local_minimum,v_local_base+(coalesce(v_booking_distance_km,0)*v_local_rate)),2);' || chr(10) ||
    '    v_local_discount_amount := round(v_local_original*v_local_discount_percent/100,2);' || chr(10) ||
    '    v_local_total := greatest(v_local_minimum,round(v_local_original-v_local_discount_amount,2));' || chr(10) ||
    '    v_local_discount_amount := round(v_local_original-v_local_total,2);';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local accepted fare discount calculation anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '''minimum_fare'',v_local_minimum,''distance_km'',v_booking_distance_km,';
  v_new := '''minimum_fare'',v_local_minimum,''original_fare'',v_local_original,''discount_percent'',v_local_discount_percent,''discount_amount'',v_local_discount_amount,''distance_km'',v_booking_distance_km,';
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

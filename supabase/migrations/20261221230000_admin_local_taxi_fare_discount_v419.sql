-- v419: Admin-controlled discount for Local Taxi fare rules and quotes.
ALTER TABLE public.fare_rules ADD COLUMN IF NOT EXISTS discount_percent numeric NOT NULL DEFAULT 0;
ALTER TABLE public.fare_rules DROP CONSTRAINT IF EXISTS fare_rules_discount_percent_check;
ALTER TABLE public.fare_rules ADD CONSTRAINT fare_rules_discount_percent_check CHECK(discount_percent>=0 AND discount_percent<=100);
DO $$
DECLARE d text; o text;
BEGIN
 SELECT pg_get_functiondef('public.admin_save_fare_rule_v2(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean)'::regprocedure) INTO d;
 d:=replace(d,'admin_save_fare_rule_v2(','admin_save_fare_rule_v3(');
 d:=replace(d,'p_active boolean)','p_active boolean, p_discount_percent numeric)');
 o:='OR p_night_surcharge_percent IS NULL OR p_included_km IS NULL OR p_included_fare IS NULL';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin discount null validation missing'; END IF; d:=replace(d,o,o||' OR p_discount_percent IS NULL');
 o:='OR p_night_surcharge_percent<0 OR p_night_surcharge_percent>300';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin discount bounds missing'; END IF; d:=replace(d,o,o||' OR p_discount_percent<0 OR p_discount_percent>100');
 o:='OR p_night_surcharge_percent=''NaN''::numeric';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin discount NaN validation missing'; END IF; d:=replace(d,o,o||' OR p_discount_percent=''NaN''::numeric');
 o:='included_km,included_fare,active_from,active';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin insert columns missing'; END IF; d:=replace(d,o,'included_km,included_fare,discount_percent,active_from,active');
 o:='p_included_km,p_included_fare,coalesce(p_active_from,now()),coalesce(p_active,true)';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin insert values missing'; END IF; d:=replace(d,o,'p_included_km,p_included_fare,p_discount_percent,coalesce(p_active_from,now()),coalesce(p_active,true)');
 o:='included_km=p_included_km,included_fare=p_included_fare,active_from=coalesce(p_active_from,now())';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin update values missing'; END IF; d:=replace(d,o,'included_km=p_included_km,included_fare=p_included_fare,discount_percent=p_discount_percent,active_from=coalesce(p_active_from,now())');
 o:='''included_fare'',p_included_fare,''active'',p_active';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Admin audit data missing'; END IF; d:=replace(d,o,'''included_fare'',p_included_fare,''discount_percent'',p_discount_percent,''active'',p_active');
 EXECUTE d;
END $$;
REVOKE ALL ON FUNCTION public.admin_save_fare_rule_v3(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_fare_rule_v3(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric) TO authenticated;
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.quote_taxi_fare(text,text,numeric,integer,timestamptz,numeric,numeric,numeric,numeric)'::regprocedure) INTO d;
 o:='v_total numeric;'; IF position(o in d)=0 THEN RAISE EXCEPTION 'Generic quote declaration missing'; END IF;
 d:=replace(d,o,o||chr(10)||'v_original_total numeric;'||chr(10)||'v_discount_amount numeric;');
 o:='v_total := greatest(v_rule.minimum_fare, v_subtotal + v_gst) + v_waiting + v_night_charge'||chr(10)||'+ coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);';
 n:='v_original_total := greatest(v_rule.minimum_fare, v_subtotal + v_gst) + v_waiting + v_night_charge'||chr(10)||'+ coalesce(p_toll,0) + coalesce(p_parking,0) + coalesce(p_permit,0);'||chr(10)||'v_discount_amount:=round(v_original_total*v_rule.discount_percent/100,2);'||chr(10)||'v_total:=greatest(v_rule.minimum_fare,round(v_original_total-v_discount_amount,2));'||chr(10)||'v_discount_amount:=round(v_original_total-v_total,2);';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Generic quote calculation missing'; END IF; d:=replace(d,o,n);
 o:='''subtotal'',round(v_subtotal,2),''total_fare'',round(v_total,2),''fare_rule_id'',v_rule.id';
 n:='''subtotal'',round(v_subtotal,2),''original_fare'',round(v_original_total,2),''discount_percent'',v_rule.discount_percent,''discount_amount'',v_discount_amount,''total_fare'',round(v_total,2),''fare_rule_id'',v_rule.id';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Generic quote JSON missing'; END IF; d:=replace(d,o,n); EXECUTE d;
END $$;
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.customer_quote_nearest_local_taxi_driver_fare(double precision,double precision,text,text,numeric,text)'::regprocedure) INTO d;
 o:='v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,p.updated_at';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Nearest RTO select missing'; END IF;
 d:=replace(d,o,'v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent,p.updated_at');
 o:='''base_fare'',v_driver.base_fare,''total_fare'',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),';
 n:='''base_fare'',v_driver.base_fare,'||
 '''original_fare'',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km)),'||
 '''discount_percent'',v_driver.discount_percent,'||
 '''discount_amount'',round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))-greatest(v_driver.minimum_fare,round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))*(1-v_driver.discount_percent/100),2)),2),'||
 '''total_fare'',greatest(v_driver.minimum_fare,round(greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))*(1-v_driver.discount_percent/100),2)),';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Nearest RTO JSON missing'; END IF; d:=replace(d,o,n); EXECUTE d;
END $$;
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO d;
 o:='v_local_minimum numeric; v_local_total numeric;';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Driver discount declarations missing'; END IF;
 d:=replace(d,o,'v_local_minimum numeric; v_local_discount_percent numeric:=0; v_local_original numeric; v_local_discount_amount numeric; v_local_total numeric;');
 o:='SELECT fr.per_km,fr.base_fare,fr.minimum_fare INTO v_local_rate,v_local_base,v_local_minimum';
 n:='SELECT fr.per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent INTO v_local_rate,v_local_base,v_local_minimum,v_local_discount_percent';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Driver discount select missing'; END IF; d:=replace(d,o,n);
 o:='v_local_total:=round(greatest(coalesce(v_local_minimum,0),coalesce(v_local_base,0)+(coalesce(v_booking_distance_km,0)*coalesce(v_local_rate,0))),2);';
 n:='v_local_original:=round(greatest(coalesce(v_local_minimum,0),coalesce(v_local_base,0)+(coalesce(v_booking_distance_km,0)*coalesce(v_local_rate,0))),2);'||chr(10)||'v_local_discount_amount:=round(v_local_original*v_local_discount_percent/100,2);'||chr(10)||'v_local_total:=greatest(coalesce(v_local_minimum,0),round(v_local_original-v_local_discount_amount,2));'||chr(10)||'v_local_discount_amount:=round(v_local_original-v_local_total,2);';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Driver discount calculation missing'; END IF; d:=replace(d,o,n);
 o:='''minimum_fare'',v_local_minimum,''distance_km'',v_booking_distance_km,';
 n:='''minimum_fare'',v_local_minimum,''original_fare'',v_local_original,''discount_percent'',v_local_discount_percent,''discount_amount'',v_local_discount_amount,''distance_km'',v_booking_distance_km,';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Driver discount snapshot missing'; END IF; d:=replace(d,o,n); EXECUTE d;
END $$;
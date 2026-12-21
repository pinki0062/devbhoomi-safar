-- v422: Apply fare-rule discounts to Local AC Car and Outstation Personal quotes.
-- Personal booking charges, waiting, night and route extras remain outside the
-- fare-rule discount; minimum fare floors remain respected.
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.quote_local_ac_car_fare(text,text,numeric,integer,timestamp with time zone,numeric,numeric,numeric)'::regprocedure) INTO d;
 o:='b numeric;';
 n:='b numeric; v_original_total numeric; v_discounted_base numeric; v_discount_amount numeric;';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Local AC quote declarations missing'; END IF; d:=replace(d,o,n);
 o:='b:=CASE c'||chr(10)||'   WHEN ''sedan'' THEN 200'||chr(10)||'   WHEN ''max_bolero'' THEN 300'||chr(10)||'   WHEN ''suv_muv'' THEN 250'||chr(10)||'   WHEN ''innova_crysta'' THEN 350'||chr(10)||'   ELSE 0'||chr(10)||' END;';
 n:=o||chr(10)||'v_original_total:=m+w+x+b+coalesce(p_toll,0)+coalesce(p_parking,0)+coalesce(p_permit,0);'||chr(10)||'v_discount_amount:=round(m*r.discount_percent/100,2);'||chr(10)||'v_discounted_base:=greatest(r.minimum_fare,round(m-v_discount_amount,2));'||chr(10)||'v_discount_amount:=round(m-v_discounted_base,2);';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Local AC quote calculation anchor missing'; END IF; d:=replace(d,o,n);
 o:='''subtotal'',m,''total_fare'',round(m+w+x+b+coalesce(p_toll,0)+coalesce(p_parking,0)+coalesce(p_permit,0),2),';
 n:='''subtotal'',m,''original_fare'',round(v_original_total,2),''discount_percent'',r.discount_percent,''discount_amount'',v_discount_amount,''total_fare'',round(v_discounted_base+w+x+b+coalesce(p_toll,0)+coalesce(p_parking,0)+coalesce(p_permit,0),2),';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Local AC quote JSON anchor missing'; END IF; d:=replace(d,o,n); EXECUTE d;
END $$;
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.customer_quote_personal_outstation_route_fare(double precision,double precision,double precision,double precision,text,text,numeric,timestamp with time zone,text)'::regprocedure) INTO d;
 o:='v_booking_charge numeric;';
 n:='v_booking_charge numeric; v_original_base numeric; v_discounted_base numeric; v_discount_amount numeric;';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Personal quote declarations missing'; END IF; d:=replace(d,o,n);
 o:='v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare';
 n:='v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Personal quote RTO fare select missing'; END IF; d:=replace(d,o,n);
 o:='RETURN jsonb_build_object('||chr(10)||'  ''availability_id'',v_driver.availability_id,''vehicle_id'',v_driver.vehicle_id,''driver_id'',v_driver.driver_id,';
 n:='v_original_base:=greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km));'||chr(10)||' v_discount_amount:=round(v_original_base*v_driver.discount_percent/100,2);'||chr(10)||' v_discounted_base:=greatest(v_driver.minimum_fare,round(v_original_base-v_discount_amount,2));'||chr(10)||' v_discount_amount:=round(v_original_base-v_discounted_base,2);'||chr(10)||' RETURN jsonb_build_object('||chr(10)||'  ''availability_id'',v_driver.availability_id,''vehicle_id'',v_driver.vehicle_id,''driver_id'',v_driver.driver_id,';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Personal quote return anchor missing'; END IF; d:=replace(d,o,n);
 o:='''rate_per_km'',v_driver.rate_per_km,''terrain'',v_driver.terrain,''base_fare'',v_driver.base_fare,'||chr(10)||'  ''personal_booking_charge'',v_booking_charge,'||chr(10)||'  ''total_fare'',greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km))+v_booking_charge,';
 n:='''rate_per_km'',v_driver.rate_per_km,''terrain'',v_driver.terrain,''base_fare'',v_driver.base_fare,'||chr(10)||'  ''original_fare'',v_original_base+v_booking_charge,''discount_percent'',v_driver.discount_percent,''discount_amount'',v_discount_amount,'||chr(10)||'  ''personal_booking_charge'',v_booking_charge,'||chr(10)||'  ''total_fare'',v_discounted_base+v_booking_charge,';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Personal quote JSON fare anchor missing'; END IF; d:=replace(d,o,n); EXECUTE d;
END $$;
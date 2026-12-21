-- v420: Apply Admin fare-rule discount to Sharing Trip route fare.
ALTER TABLE public.shared_taxi_trips ADD COLUMN IF NOT EXISTS original_route_fare numeric, ADD COLUMN IF NOT EXISTS discount_percent numeric NOT NULL DEFAULT 0, ADD COLUMN IF NOT EXISTS discount_amount numeric NOT NULL DEFAULT 0;
ALTER TABLE public.shared_taxi_trips DROP CONSTRAINT IF EXISTS shared_taxi_trips_discount_percent_check;
ALTER TABLE public.shared_taxi_trips ADD CONSTRAINT shared_taxi_trips_discount_percent_check CHECK(discount_percent>=0 AND discount_percent<=100 AND discount_amount>=0);
DO $$
DECLARE d text; o text; n text;
BEGIN
 SELECT pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) INTO d;
 o:='v_min numeric;'||chr(10)||'v_total_route_fare numeric;';
 n:='v_min numeric;'||chr(10)||'v_discount_percent numeric:=0;'||chr(10)||'v_original_route_fare numeric;'||chr(10)||'v_discount_amount numeric;'||chr(10)||'v_total_route_fare numeric;';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing discount declarations missing'; END IF; d:=replace(d,o,n);
 o:='SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare'||chr(10)||'INTO v_fare_rule_id, v_rate, v_base, v_min';
 n:='SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare, fr.discount_percent'||chr(10)||'INTO v_fare_rule_id, v_rate, v_base, v_min, v_discount_percent';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing fare-rule select missing'; END IF; d:=replace(d,o,n);
 o:='v_total_route_fare := greatest('||chr(10)||'v_min,'||chr(10)||'v_base + (p_distance_km * v_rate),'||chr(10)||'CASE'||chr(10)||'WHEN lower(v_area.area_type)=''hilly'''||chr(10)||'AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9'||chr(10)||'THEN 2800::numeric'||chr(10)||'ELSE 0::numeric'||chr(10)||'END'||chr(10)||');';
 n:='v_original_route_fare := greatest('||chr(10)||'v_min,'||chr(10)||'v_base + (p_distance_km * v_rate),'||chr(10)||'CASE'||chr(10)||'WHEN lower(v_area.area_type)=''hilly'''||chr(10)||'AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9'||chr(10)||'THEN 2800::numeric'||chr(10)||'ELSE 0::numeric'||chr(10)||'END'||chr(10)||');'||chr(10)||'v_discount_amount:=round(v_original_route_fare*v_discount_percent/100,2);'||chr(10)||'v_total_route_fare:=greatest(v_min,CASE WHEN lower(v_area.area_type)=''hilly'' AND GREATEST(v_vehicle_seats,v_rc_passenger_capacity)>=9 THEN 2800::numeric ELSE 0::numeric END,round(v_original_route_fare-v_discount_amount,2));'||chr(10)||'v_discount_amount:=round(v_original_route_fare-v_total_route_fare,2);';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing fare calculation missing'; END IF; d:=replace(d,o,n);
 o:='pickup_service_area_id, pickup_district, pickup_locality, total_route_fare,';
 n:='pickup_service_area_id, pickup_district, pickup_locality, original_route_fare, discount_percent, discount_amount, total_route_fare,';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing insert columns missing'; END IF; d:=replace(d,o,n);
 o:='v_area.district, v_area.locality, v_total_route_fare, v_cutoff, NULL, NULL';
 n:='v_area.district, v_area.locality, v_original_route_fare, v_discount_percent, v_discount_amount, v_total_route_fare, v_cutoff, NULL, NULL';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing insert values missing'; END IF; d:=replace(d,o,n);
 o:='''base_fare'', v_base, ''minimum_fare'', v_min,';
 n:='''base_fare'', v_base, ''minimum_fare'', v_min, ''original_route_fare'',v_original_route_fare,''discount_percent'',v_discount_percent,''discount_amount'',v_discount_amount,';
 IF position(o in d)=0 THEN RAISE EXCEPTION 'Sharing audit fields missing'; END IF; d:=replace(d,o,n);
 EXECUTE d;
END $$;
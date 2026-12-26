-- User-confirmed 2026-12-21 separate Master Fare chart. No existing or confirmed booking data is updated.
-- New mode-specific rows preserve legacy RTO/local rates for existing workflows.
ALTER TABLE public.fare_rules ADD COLUMN IF NOT EXISTS personal_booking_charge numeric NOT NULL DEFAULT 0 CHECK(personal_booking_charge>=0 AND personal_booking_charge<>'NaN'::numeric);
CREATE OR REPLACE FUNCTION private.dsafar_mode_fare_key(p_mode text,p_category text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT CASE WHEN p_mode IN ('sharing','personal') THEN p_mode||'_'||
 CASE lower(trim(p_category)) WHEN 'sedan' THEN 'sedan' WHEN 'hatchback' THEN 'sedan' WHEN 'max_bolero' THEN 'max_bolero'
 WHEN 'suv_muv' THEN 'suv_muv' WHEN 'seven_seater' THEN 'suv_muv' WHEN 'innova_crysta' THEN 'innova_crysta' WHEN 'tempo_traveller' THEN 'tempo_traveller' END END
$$;
REVOKE ALL ON FUNCTION private.dsafar_mode_fare_key(text,text) FROM PUBLIC,anon,authenticated;
-- Explicit minimum is included in the displayed route total, not a separate surcharge.
-- Existing 2800 driver earnings example was not approved as a blanket customer charge.
INSERT INTO public.fare_rules(area_type,vehicle_category,base_fare,minimum_fare,per_km,waiting_rate,night_rate,night_surcharge_percent,included_km,included_fare,discount_percent,active_from,active,personal_booking_charge)
SELECT area,key,base,minfare,rate,waiting,0,night,0,0,0,now(),true,booking_charge
FROM (VALUES
 ('plain','sharing_sedan',50,800,20,2,20,0),('hilly','sharing_sedan',50,800,22,2,20,0),
 ('plain','sharing_max_bolero',50,800,20,2,20,0),('hilly','sharing_max_bolero',50,800,22,2,20,0),
 ('plain','sharing_suv_muv',50,800,23,2,20,0),('hilly','sharing_suv_muv',50,800,25,2,20,0),
 ('plain','sharing_innova_crysta',50,800,25,2,20,0),('hilly','sharing_innova_crysta',50,800,27,2,20,0),
 ('plain','sharing_tempo_traveller',50,800,30,2,20,0),('hilly','sharing_tempo_traveller',50,800,32,2,20,0),
 ('plain','personal_sedan',0,0,34,0,0,200),('hilly','personal_sedan',0,0,36,0,0,200),
 ('plain','personal_max_bolero',0,0,36,0,0,300),('hilly','personal_max_bolero',0,0,38,0,0,300),
 ('plain','personal_suv_muv',0,0,44,0,0,250),('hilly','personal_suv_muv',0,0,46,0,0,250),
 ('plain','personal_innova_crysta',0,0,55,0,0,350),('hilly','personal_innova_crysta',0,0,57,0,0,350),
 ('plain','personal_tempo_traveller',0,0,65,0,0,0),('hilly','personal_tempo_traveller',0,0,68,0,0,0)
) r(area,key,base,minfare,rate,waiting,night,booking_charge)
WHERE NOT EXISTS(SELECT 1 FROM public.fare_rules f WHERE f.area_type=r.area AND f.vehicle_category=r.key);
CREATE OR REPLACE FUNCTION public.create_sharing_trip(p_vehicle_id uuid, p_pickup text, p_drop_location text, p_departure_at timestamp with time zone, p_total_seats integer, p_distance_km numeric, p_pickup_latitude double precision, p_pickup_longitude double precision, p_drop_latitude double precision, p_drop_longitude double precision, p_pickup_place_id text, p_drop_place_id text, p_pickup_service_area_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
v_trip_id uuid;
v_vehicle_seats integer;
v_rc_passenger_capacity integer;
v_rc_capacity_verified boolean;
v_fare_key text;
v_area public.service_areas%ROWTYPE;
v_fare_rule_id uuid;
v_rate numeric;
v_base numeric;
v_min numeric;
v_discount_percent numeric:=0;
v_original_route_fare numeric;
v_discount_amount numeric;
v_total_route_fare numeric;
v_cutoff timestamptz;
BEGIN
IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
IF NULLIF(trim(p_pickup),'') IS NULL OR NULLIF(trim(p_drop_location),'') IS NULL THEN
RAISE EXCEPTION 'Pickup and drop are required';
END IF;
IF p_departure_at IS NULL OR p_departure_at < now() + interval '2 hours' THEN
RAISE EXCEPTION 'Sharing trip must be published at least 2 hours before departure';
END IF;
IF p_total_seats IS NULL OR p_total_seats <= 0
OR p_distance_km IS NULL OR p_distance_km <= 0 OR p_distance_km > 2000 THEN
RAISE EXCEPTION 'Valid route distance and seat count are required';
END IF;
IF NOT EXISTS (
SELECT 1 FROM public.driver_profiles d
WHERE d.user_id = auth.uid() AND d.verification_status = 'approved' AND d.online = true
) THEN RAISE EXCEPTION 'Only approved online drivers can publish sharing trips'; END IF;

SELECT v.seats, v.rc_passenger_capacity, v.rc_capacity_verified,
CASE WHEN v.rto_fare_category IS NOT NULL THEN private.dsafar_mode_fare_key('sharing',v.category) END
INTO v_vehicle_seats, v_rc_passenger_capacity, v_rc_capacity_verified, v_fare_key
FROM public.vehicles v
WHERE v.id = p_vehicle_id AND v.driver_id = auth.uid()
AND v.active = true AND v.verification_status = 'approved'
FOR UPDATE;

IF NOT FOUND THEN RAISE EXCEPTION 'Active approved vehicle not found'; END IF;
IF v_rc_capacity_verified IS DISTINCT FROM true OR v_rc_passenger_capacity IS NULL OR v_rc_passenger_capacity <= 0 THEN
RAISE EXCEPTION 'Admin must verify RC passenger capacity before publishing a Sharing Trip';
END IF;
IF p_total_seats > LEAST(v_vehicle_seats, v_rc_passenger_capacity) THEN
RAISE EXCEPTION 'Seats exceed verified RC passenger capacity';
END IF;
IF GREATEST(v_vehicle_seats,v_rc_passenger_capacity) >= 9 AND p_total_seats > 6 THEN
RAISE EXCEPTION '9-seater hill Sharing vehicles are limited to 6 passenger seats';
END IF;
IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Admin must approve this vehicle RTO fare category first'; END IF;

IF p_pickup_service_area_id IS NOT NULL THEN
SELECT sa.* INTO v_area
FROM public.service_areas sa
JOIN public.driver_profiles dp ON dp.user_id=auth.uid()
WHERE sa.id=p_pickup_service_area_id AND sa.active=true
AND lower(trim(sa.district))=ANY(ARRAY(
SELECT lower(trim(x)) FROM unnest(COALESCE(dp.selected_districts,ARRAY[]::text[])) x
))
AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
OR sa.id=ANY(dp.admin_service_areas));
ELSE
SELECT sa.* INTO v_area
FROM public.service_areas sa
JOIN public.driver_profiles dp ON dp.user_id=auth.uid()
WHERE sa.active=true
AND lower(p_pickup) LIKE '%' || lower(sa.locality) || '%'
AND lower(trim(sa.district))=ANY(ARRAY(
SELECT lower(trim(x)) FROM unnest(COALESCE(dp.selected_districts,ARRAY[]::text[])) x
))
AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0
OR sa.id=ANY(dp.admin_service_areas))
ORDER BY length(sa.locality) DESC LIMIT 1;
END IF;
IF NOT FOUND THEN RAISE EXCEPTION 'Sharing Trip के लिए Pickup Service Area Admin द्वारा निर्धारित होना जरूरी है'; END IF;
IF lower(coalesce(v_area.area_type,'')) NOT IN ('hilly','plain') THEN
RAISE EXCEPTION 'इस Pickup Service Area का Hilly/Plain वर्गीकरण Admin ने अभी सेट नहीं किया है';
END IF;

SELECT fr.id, fr.per_km, fr.base_fare, fr.minimum_fare, fr.discount_percent
INTO v_fare_rule_id, v_rate, v_base, v_min, v_discount_percent
FROM public.fare_rules fr
WHERE fr.active = true AND fr.area_type = lower(v_area.area_type)
AND lower(fr.vehicle_category) = v_fare_key AND fr.active_from <= p_departure_at
ORDER BY fr.active_from DESC, fr.created_at DESC LIMIT 1;
IF NOT FOUND THEN
RAISE EXCEPTION 'Admin % fare rule is not configured for vehicle category %', lower(v_area.area_type), v_fare_key;
END IF;

IF NULLIF(trim(p_pickup_place_id),'') IS NULL OR NULLIF(trim(p_drop_place_id),'') IS NULL
OR p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL
OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL THEN
RAISE EXCEPTION 'Google Maps verified pickup and drop are required';
END IF;

v_original_route_fare := greatest(v_min,v_base + (p_distance_km * v_rate));
v_discount_amount:=round(v_original_route_fare*v_discount_percent/100,2);
v_total_route_fare:=greatest(v_min,round(v_original_route_fare-v_discount_amount,2));
v_discount_amount:=round(v_original_route_fare-v_total_route_fare,2);
v_cutoff := p_departure_at;

INSERT INTO public.shared_taxi_trips(
driver_id, vehicle_id, pickup, drop_location, departure_at, total_seats,
available_seats, fare_per_seat, status, pickup_latitude, pickup_longitude,
drop_latitude, drop_longitude, pickup_place_id, drop_place_id,
pickup_service_area_id, pickup_district, pickup_locality, original_route_fare, discount_percent, discount_amount, total_route_fare,
fare_cutoff_at, fare_locked_at, fare_locked_seats
) VALUES (
auth.uid(), p_vehicle_id, trim(p_pickup), trim(p_drop_location), p_departure_at,
p_total_seats, p_total_seats, round(v_total_route_fare / p_total_seats, 2),
'scheduled', p_pickup_latitude, p_pickup_longitude, p_drop_latitude,
p_drop_longitude, p_pickup_place_id, p_drop_place_id, v_area.id,
v_area.district, v_area.locality, v_original_route_fare, v_discount_percent, v_discount_amount, v_total_route_fare, v_cutoff, NULL, NULL
) RETURNING id INTO v_trip_id;

INSERT INTO public.audit_logs(actor_id, action, target_type, target_id, metadata)
VALUES(auth.uid(), 'sharing_trip_published', 'shared_taxi_trip', v_trip_id,
jsonb_build_object(
'distance_km', p_distance_km, 'rto_fare_category', v_fare_key,
'area_type', lower(v_area.area_type), 'pickup_service_area_id', v_area.id,
'pickup_district', v_area.district, 'pickup_locality', v_area.locality,
'fare_rule_id', v_fare_rule_id, 'fare_rate_per_km', v_rate,
'base_fare', v_base, 'minimum_fare', v_min, 'original_route_fare',v_original_route_fare,'discount_percent',v_discount_percent,'discount_amount',v_discount_amount,
'approved_minimum_route_fare',v_min,
'total_route_fare', v_total_route_fare,
'rc_passenger_capacity', v_rc_passenger_capacity,
'vehicle_registered_seats', v_vehicle_seats,
'fare_cutoff_at', v_cutoff,
'fare_basis', 'admin_pickup_area_terrain_fare_rule_x_google_route_distance'
));
RETURN v_trip_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.customer_quote_personal_outstation_route_fare(p_pickup_latitude double precision, p_pickup_longitude double precision, p_drop_latitude double precision, p_drop_longitude double precision, p_pickup text, p_vehicle_category text, p_distance_km numeric, p_scheduled_at timestamp with time zone, p_terrain text DEFAULT 'auto'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
 v_area public.service_areas%ROWTYPE;
 v_driver record;
 v_terrain text;
 v_booking_charge numeric; v_original_base numeric; v_discounted_base numeric; v_discount_amount numeric;
BEGIN
 IF auth.uid() IS NULL AND coalesce(auth.jwt()->>'role','')<>'service_role' THEN
  RAISE EXCEPTION 'Authentication required';
 END IF;
 IF p_pickup_latitude IS NULL OR p_pickup_longitude IS NULL OR p_drop_latitude IS NULL OR p_drop_longitude IS NULL
 OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180
 OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
 OR nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_vehicle_category),'') IS NULL
 OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000 OR p_scheduled_at IS NULL THEN
  RAISE EXCEPTION 'Valid pickup, drop, vehicle, schedule and verified route distance are required';
 END IF;
 SELECT * INTO v_area FROM public.service_areas sa
 WHERE sa.active=true AND lower(p_pickup) LIKE '%'||lower(sa.locality)||'%'
 ORDER BY length(sa.locality) DESC LIMIT 1;
 IF NOT FOUND OR lower(v_area.area_type) NOT IN ('plain','hilly','maidaani','pahadi') THEN
  RAISE EXCEPTION 'Pickup area terrain is not configured by Admin';
 END IF;
 v_terrain:=CASE WHEN lower(v_area.area_type) IN ('hilly','pahadi') THEN 'hilly' ELSE 'plain' END;
 IF lower(coalesce(p_terrain,'auto')) NOT IN ('auto',v_terrain) THEN
  RAISE EXCEPTION 'Terrain must be determined by Admin pickup area';
 END IF;
 SELECT r.id availability_id,v.id vehicle_id,dp.user_id driver_id,v.category,v.rto_fare_category,v.ac_type,
 round((6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))::numeric,2) pickup_deviation_km,
 round((6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2))))::numeric,2) drop_deviation_km,
 r.departure_at,r.distance_km declared_route_distance_km,r.route_duration_minutes,
 v_terrain terrain,fr.per_km rate_per_km,fr.base_fare,fr.minimum_fare,fr.discount_percent,fr.personal_booking_charge
 INTO v_driver
 FROM public.driver_personal_outstation_routes r
 JOIN public.driver_profiles dp ON dp.user_id=r.driver_id
 LEFT JOIN public.driver_subscriptions ds ON ds.driver_id=dp.user_id
 JOIN public.vehicles v ON v.id=r.vehicle_id
 JOIN public.fare_rules fr ON fr.active=true AND fr.area_type=v_terrain
 AND lower(fr.vehicle_category)=private.dsafar_mode_fare_key('personal',v.category)
 AND fr.active_from<=now()
 WHERE r.active=true AND r.departure_at>=now()+interval '15 minutes'
 AND (NOT EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) OR
      (ds.exempt_by_admin=true OR (ds.status='trialing' AND ds.trial_ends_at>now()) OR (ds.status='active' AND ds.current_period_end>now())))
 AND r.departure_at BETWEEN p_scheduled_at-interval '60 minutes' AND p_scheduled_at+interval '60 minutes'
 AND dp.verification_status='approved' AND dp.online=true
 AND v.active=true AND v.verification_status='approved' AND v.rc_capacity_verified=true
 AND lower(v.category)=lower(trim(p_vehicle_category)) AND v.rto_fare_category IS NOT NULL
 AND (6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))<=10
 AND (6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2))))<=10
 ORDER BY
 (6371*2*asin(sqrt(power(sin(radians(r.pickup_latitude-p_pickup_latitude)/2),2)+cos(radians(p_pickup_latitude))*cos(radians(r.pickup_latitude))*power(sin(radians(r.pickup_longitude-p_pickup_longitude)/2),2))))+
 (6371*2*asin(sqrt(power(sin(radians(r.drop_latitude-p_drop_latitude)/2),2)+cos(radians(p_drop_latitude))*cos(radians(r.drop_latitude))*power(sin(radians(r.drop_longitude-p_drop_longitude)/2),2)))) ASC
 LIMIT 1;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'इस Route और समय के लिए 10 km Pickup/Drop तथा ±60 मिनट की सीमा में कोई Approved Driver उपलब्ध नहीं है';
 END IF;
 v_booking_charge:=v_driver.personal_booking_charge;
 v_original_base:=greatest(v_driver.minimum_fare,v_driver.base_fare+(v_driver.rate_per_km*p_distance_km));
 v_discount_amount:=round(v_original_base*v_driver.discount_percent/100,2);
 v_discounted_base:=greatest(v_driver.minimum_fare,round(v_original_base-v_discount_amount,2));
 v_discount_amount:=round(v_original_base-v_discounted_base,2);
 RETURN jsonb_build_object(
  'availability_id',v_driver.availability_id,'vehicle_id',v_driver.vehicle_id,'driver_id',v_driver.driver_id,
  'vehicle_category',v_driver.category,'rto_fare_category',v_driver.rto_fare_category,'ac_type',v_driver.ac_type,
  'driver_distance_km',v_driver.pickup_deviation_km,'pickup_deviation_km',v_driver.pickup_deviation_km,'drop_deviation_km',v_driver.drop_deviation_km,
  'driver_departure_at',v_driver.departure_at,'driver_route_duration_minutes',v_driver.route_duration_minutes,
  'declared_route_distance_km',v_driver.declared_route_distance_km,'route_distance_km',p_distance_km,
  'rate_per_km',v_driver.rate_per_km,'terrain',v_driver.terrain,'base_fare',v_driver.base_fare,
  'original_fare',v_original_base+v_booking_charge,'discount_percent',v_driver.discount_percent,'discount_amount',v_discount_amount,
  'personal_booking_charge',v_booking_charge,
  'total_fare',v_discounted_base+v_booking_charge,
  'quoted_at',now()
 );
END
$function$;

CREATE OR REPLACE FUNCTION public.quote_personal_round_trip_server(p_customer_id uuid, p_vehicle_category text, p_pickup text, p_drop text, p_departure timestamp with time zone, p_return_at timestamp with time zone, p_out_distance numeric, p_return_distance numeric, p_out_minutes integer, p_return_minutes integer, p_pickup_lat double precision, p_pickup_lng double precision, p_drop_lat double precision, p_drop_lng double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_out jsonb; v_out_area jsonb; v_return_area jsonb; v_return_rule public.fare_rules%ROWTYPE;
 v_driver uuid; v_vehicle uuid; v_availability uuid; v_fare_key text; v_out_fare numeric; v_return_original numeric; v_return_fare numeric; v_return_end timestamptz;
BEGIN
 IF coalesce(auth.jwt()->>'role','')<>'service_role' OR p_customer_id IS NULL THEN RAISE EXCEPTION 'Server verified customer required'; END IF;
 IF p_out_distance IS NULL OR p_return_distance IS NULL OR p_out_distance NOT BETWEEN 0.01 AND 2000 OR p_return_distance NOT BETWEEN 0.01 AND 2000 OR
  p_out_minutes IS NULL OR p_return_minutes IS NULL OR p_out_minutes NOT BETWEEN 1 AND 2880 OR p_return_minutes NOT BETWEEN 1 AND 2880 OR
  p_departure IS NULL OR p_return_at IS NULL OR p_departure<now() OR p_return_at<p_departure+make_interval(mins=>p_out_minutes) THEN RAISE EXCEPTION 'Invalid outbound or return schedule'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.platform_service_settings WHERE service_key='outstation_taxi' AND enabled) THEN RAISE EXCEPTION 'Personal Taxi service is not available'; END IF;
 v_out_area:=public.resolve_round_trip_service_area(p_pickup_lat,p_pickup_lng);
 v_return_area:=public.resolve_round_trip_service_area(p_drop_lat,p_drop_lng);
 v_out:=public.customer_quote_personal_outstation_route_fare(p_pickup_lat,p_pickup_lng,p_drop_lat,p_drop_lng,p_pickup,p_vehicle_category,p_out_distance,p_departure,'auto');
 IF v_out->>'terrain' IS DISTINCT FROM v_out_area->>'area_type' THEN RAISE EXCEPTION 'Pickup fare area does not match verified GPS'; END IF;
 v_driver:=(v_out->>'driver_id')::uuid; v_vehicle:=(v_out->>'vehicle_id')::uuid; v_availability:=(v_out->>'availability_id')::uuid;
 IF p_return_at<(v_out->>'driver_departure_at')::timestamptz+make_interval(mins=>p_out_minutes) THEN RAISE EXCEPTION 'Return must begin after the driver outbound journey'; END IF;
 v_return_end:=p_return_at+make_interval(mins=>p_return_minutes);
 IF private.round_trip_conflicts(v_driver,v_vehicle,least(p_departure,(v_out->>'driver_departure_at')::timestamptz),v_return_end,NULL,NULL,v_availability,true) THEN RAISE EXCEPTION 'Vehicle or driver unavailable for the full round trip'; END IF;
 SELECT private.dsafar_mode_fare_key('personal',v.category) INTO v_fare_key FROM public.vehicles v WHERE v.id=v_vehicle AND v.driver_id=v_driver AND v.active AND v.verification_status='approved' AND v.rc_capacity_verified;
 IF v_fare_key IS NULL THEN RAISE EXCEPTION 'Vehicle fare classification is unavailable'; END IF;
 SELECT * INTO v_return_rule FROM public.fare_rules f WHERE f.active AND f.area_type=v_return_area->>'area_type' AND lower(f.vehicle_category)=v_fare_key AND f.active_from<=p_return_at ORDER BY f.active_from DESC,f.created_at DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'Return fare rule is not configured'; END IF;
 v_out_fare:=(v_out->>'total_fare')::numeric;
 v_return_original:=greatest(v_return_rule.minimum_fare,v_return_rule.base_fare+v_return_rule.per_km*p_return_distance);
 v_return_fare:=greatest(v_return_rule.minimum_fare,round(v_return_original*(1-coalesce(v_return_rule.discount_percent,0)/100),2));
 RETURN v_out||jsonb_build_object('total_fare',v_out_fare+v_return_fare,'original_fare',(v_out->>'original_fare')::numeric+v_return_original,'discount_amount',(v_out->>'discount_amount')::numeric+v_return_original-v_return_fare,
  'round_trip',jsonb_build_object('return_at',p_return_at,'return_end_at',v_return_end,'outbound_at',p_departure,'reserved_from',least(p_departure,(v_out->>'driver_departure_at')::timestamptz),
    'outbound_duration_minutes',p_out_minutes,'return_duration_minutes',p_return_minutes,'outbound_distance_km',p_out_distance,'return_distance_km',p_return_distance,
    'outbound_fare',v_out_fare,'return_fare',v_return_fare,'outbound_area_id',v_out_area->>'id','return_area_id',v_return_area->>'id','return_terrain',v_return_area->>'area_type','return_rate_per_km',v_return_rule.per_km,'return_discount_percent',v_return_rule.discount_percent));
END $function$;

CREATE OR REPLACE FUNCTION public.admin_save_fare_rule_v3(p_rule_id uuid, p_area_type text, p_vehicle_category text, p_base_fare numeric, p_minimum_fare numeric, p_per_km numeric, p_waiting_rate numeric, p_night_rate numeric, p_night_surcharge_percent numeric, p_included_km numeric, p_included_fare numeric, p_active_from timestamp with time zone, p_active boolean, p_discount_percent numeric)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE
 v_id uuid;
 v_category text:=lower(trim(coalesce(p_vehicle_category,'')));
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN
  RAISE EXCEPTION 'Fare management permission required';
 END IF;
 IF p_area_type NOT IN ('hilly','plain')
  OR v_category NOT IN ('scooter','bike','car','auto','taxi','sedan','max_bolero','suv_muv','innova_crysta','sadharan_non_ac','sadharan_ac','deluxe_non_ac','deluxe_ac','luxury_non_ac','super_luxury_non_ac','sharing_sedan','sharing_max_bolero','sharing_suv_muv','sharing_innova_crysta','sharing_tempo_traveller','personal_sedan','personal_max_bolero','personal_suv_muv','personal_innova_crysta','personal_tempo_traveller')
  OR p_base_fare IS NULL OR p_minimum_fare IS NULL OR p_per_km IS NULL
  OR p_waiting_rate IS NULL OR p_night_rate IS NULL
  OR p_night_surcharge_percent IS NULL OR p_included_km IS NULL OR p_included_fare IS NULL OR p_discount_percent IS NULL
  OR p_base_fare<0 OR p_minimum_fare<0 OR p_per_km<0 OR p_waiting_rate<0 OR p_night_rate<0
  OR p_night_surcharge_percent<0 OR p_night_surcharge_percent>300 OR p_discount_percent<0 OR p_discount_percent>100 OR p_included_km<0 OR p_included_fare<0
  OR p_base_fare='NaN'::numeric OR p_minimum_fare='NaN'::numeric OR p_per_km='NaN'::numeric
  OR p_waiting_rate='NaN'::numeric OR p_night_rate='NaN'::numeric OR p_night_surcharge_percent='NaN'::numeric OR p_discount_percent='NaN'::numeric
  OR p_included_km='NaN'::numeric OR p_included_fare='NaN'::numeric
 THEN RAISE EXCEPTION 'Invalid fare rule values or vehicle category'; END IF;
 IF v_category='auto' AND (p_included_km<=0 OR p_included_fare<=0) THEN
  RAISE EXCEPTION 'Auto fare requires an included distance and its fare amount';
 END IF;
 IF v_category<>'auto' AND (p_included_km<>0 OR p_included_fare<>0) THEN
  RAISE EXCEPTION 'Included distance/fare is currently reserved for Auto fare slabs';
 END IF;
 IF coalesce(p_active,true) THEN
  UPDATE public.fare_rules SET active=false
  WHERE area_type=p_area_type AND lower(trim(vehicle_category))=v_category
    AND active=true AND (p_rule_id IS NULL OR id<>p_rule_id);
 END IF;
 IF p_rule_id IS NULL THEN
  INSERT INTO public.fare_rules(area_type,vehicle_category,base_fare,minimum_fare,per_km,waiting_rate,night_rate,night_surcharge_percent,included_km,included_fare,discount_percent,active_from,active)
  VALUES(p_area_type,trim(p_vehicle_category),p_base_fare,p_minimum_fare,p_per_km,p_waiting_rate,p_night_rate,p_night_surcharge_percent,p_included_km,p_included_fare,p_discount_percent,coalesce(p_active_from,now()),coalesce(p_active,true))
  RETURNING id INTO v_id;
 ELSE
  UPDATE public.fare_rules SET area_type=p_area_type,vehicle_category=trim(p_vehicle_category),base_fare=p_base_fare,minimum_fare=p_minimum_fare,
   per_km=p_per_km,waiting_rate=p_waiting_rate,night_rate=p_night_rate,night_surcharge_percent=p_night_surcharge_percent,
   included_km=p_included_km,included_fare=p_included_fare,discount_percent=p_discount_percent,active_from=coalesce(p_active_from,now()),active=coalesce(p_active,false)
  WHERE id=p_rule_id RETURNING id INTO v_id;
  IF v_id IS NULL THEN RAISE EXCEPTION 'Fare rule not found'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'fare_rule_saved_v3','fare_rule',v_id,jsonb_build_object(
  'area_type',p_area_type,'vehicle_category',v_category,'base_fare',p_base_fare,'minimum_fare',p_minimum_fare,
  'per_km',p_per_km,'waiting_rate',p_waiting_rate,'night_rate',p_night_rate,'night_surcharge_percent',p_night_surcharge_percent,
  'included_km',p_included_km,'included_fare',p_included_fare,'discount_percent',p_discount_percent,'active',p_active));
 RETURN v_id;
END;
$function$;
-- Keep existing legacy v3 API; new UI can update an authorized Personal booking charge atomically.
CREATE OR REPLACE FUNCTION private.admin_save_mode_fare_rule_v4(
 p_rule_id uuid,p_area_type text,p_vehicle_category text,p_base_fare numeric,p_minimum_fare numeric,p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,p_night_surcharge_percent numeric,p_included_km numeric,p_included_fare numeric,p_active_from timestamptz,p_active boolean,p_discount_percent numeric,p_personal_booking_charge numeric
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_id uuid;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('fare_management') THEN RAISE EXCEPTION 'Fare management permission required' USING ERRCODE='42501'; END IF;
 IF p_personal_booking_charge IS NULL OR p_personal_booking_charge<0 OR p_personal_booking_charge='NaN'::numeric OR p_personal_booking_charge>100000 OR (p_vehicle_category NOT LIKE 'personal_%' AND p_personal_booking_charge<>0) THEN RAISE EXCEPTION 'Invalid Personal booking charge'; END IF;
 v_id:=public.admin_save_fare_rule_v3(p_rule_id,p_area_type,p_vehicle_category,p_base_fare,p_minimum_fare,p_per_km,p_waiting_rate,p_night_rate,p_night_surcharge_percent,p_included_km,p_included_fare,p_active_from,p_active,p_discount_percent);
 UPDATE public.fare_rules SET personal_booking_charge=p_personal_booking_charge WHERE id=v_id;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'fare_mode_booking_charge_saved','fare_rule',v_id,jsonb_build_object('personal_booking_charge',p_personal_booking_charge));
 RETURN v_id;
END $$;
REVOKE ALL ON FUNCTION private.admin_save_mode_fare_rule_v4(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric,numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.admin_save_mode_fare_rule_v4(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric,numeric) TO authenticated;


CREATE OR REPLACE FUNCTION public.admin_save_mode_fare_rule_v4(
 p_rule_id uuid,p_area_type text,p_vehicle_category text,p_base_fare numeric,p_minimum_fare numeric,p_per_km numeric,p_waiting_rate numeric,p_night_rate numeric,p_night_surcharge_percent numeric,p_included_km numeric,p_included_fare numeric,p_active_from timestamptz,p_active boolean,p_discount_percent numeric,p_personal_booking_charge numeric
) RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT private.admin_save_mode_fare_rule_v4($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
$$;
REVOKE ALL ON FUNCTION public.admin_save_mode_fare_rule_v4(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric,numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.admin_save_mode_fare_rule_v4(uuid,text,text,numeric,numeric,numeric,numeric,numeric,numeric,numeric,numeric,timestamptz,boolean,numeric,numeric) TO authenticated;
CREATE OR REPLACE FUNCTION public.driver_publish_personal_outstation_route(p_vehicle_id uuid, p_pickup text, p_drop_location text, p_pickup_place_id text, p_drop_place_id text, p_pickup_latitude double precision, p_pickup_longitude double precision, p_drop_latitude double precision, p_drop_longitude double precision, p_departure_at timestamp with time zone, p_distance_km numeric, p_route_duration_minutes integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
DECLARE v_driver uuid := auth.uid(); v_route_id uuid; v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
IF v_driver IS NULL THEN RAISE EXCEPTION 'पहले Driver OTP Login करें'; END IF;
IF NOT EXISTS (SELECT 1 FROM public.platform_service_settings WHERE service_key='outstation_taxi' AND enabled=true) THEN
RAISE EXCEPTION 'Outstation Taxi सेवा शीघ्र शुरू होगी'; END IF;
IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver AND dp.verification_status='approved' AND dp.online=true) THEN
RAISE EXCEPTION 'Approved और Online Driver होना जरूरी है'; END IF;
IF NOT EXISTS (SELECT 1 FROM public.vehicles v WHERE v.id=p_vehicle_id AND v.driver_id=v_driver AND v.active=true AND v.verification_status='approved'
AND v.rc_capacity_verified=true AND v.rc_passenger_capacity>=2 AND v.rto_fare_category IS NOT NULL AND lower(v.category) NOT IN ('bike','scooter','auto')) THEN
RAISE EXCEPTION 'केवल Approved Car/Taxi और verified RC capacity वाला वाहन चुनें'; END IF;
IF nullif(trim(p_pickup),'') IS NULL OR nullif(trim(p_drop_location),'') IS NULL OR nullif(trim(p_pickup_place_id),'') IS NULL OR nullif(trim(p_drop_place_id),'') IS NULL
OR p_pickup_latitude NOT BETWEEN -90 AND 90 OR p_pickup_longitude NOT BETWEEN -180 AND 180 OR p_drop_latitude NOT BETWEEN -90 AND 90 OR p_drop_longitude NOT BETWEEN -180 AND 180
OR p_departure_at < now()+interval '15 minutes' OR p_distance_km IS NULL OR p_distance_km<=0 OR p_distance_km>2000
OR p_route_duration_minutes IS NULL OR p_route_duration_minutes<=0 OR p_route_duration_minutes>2880 THEN
RAISE EXCEPTION 'Route, Google Places location, future departure और verified distance/time सही भरें'; END IF;
IF EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) THEN
 SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver FOR UPDATE;
IF NOT FOUND OR (v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT (v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT (v_sub.status='active' AND v_sub.current_period_end>now())) THEN
RAISE EXCEPTION 'Driver subscription active होना जरूरी है'; END IF;
END IF;
IF EXISTS (
SELECT 1 FROM public.driver_personal_outstation_routes r
WHERE r.driver_id=v_driver AND r.active=true
AND r.departure_at < p_departure_at + make_interval(mins => greatest(120,p_route_duration_minutes+60))
AND r.departure_at + make_interval(mins => greatest(120,r.route_duration_minutes+60)) > p_departure_at
) THEN RAISE EXCEPTION 'आपकी दूसरी Personal Outstation Route का समय इससे टकरा रहा है। पहले पुराना Route बंद करें या अलग समय चुनें।'; END IF;
INSERT INTO public.driver_personal_outstation_routes(driver_id,vehicle_id,pickup,drop_location,pickup_place_id,drop_place_id,pickup_latitude,pickup_longitude,drop_latitude,drop_longitude,departure_at,distance_km,route_duration_minutes)
VALUES(v_driver,p_vehicle_id,trim(p_pickup),trim(p_drop_location),trim(p_pickup_place_id),trim(p_drop_place_id),p_pickup_latitude,p_pickup_longitude,p_drop_latitude,p_drop_longitude,p_departure_at,p_distance_km,p_route_duration_minutes)
RETURNING id INTO v_route_id;
INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver,'personal_outstation_route_published','driver_personal_outstation_routes',v_route_id,jsonb_build_object('vehicle_id',p_vehicle_id,'pickup',p_pickup,'drop_location',p_drop_location,'departure_at',p_departure_at));
RETURN v_route_id;
END $function$;


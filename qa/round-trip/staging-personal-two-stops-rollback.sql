-- Append to existing round trip fixture within the same rollback transaction.
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims',jsonb_build_object('role','service_role')::text,true);
SELECT public.publish_verified_personal_route('00000000-0000-4000-8000-000000000303','00000000-0000-4000-8100-000000000303','QA Round A','QA Round B','fixture-a','fixture-b',29.005,78.005,29.005,78.025,date_trunc('day',now())+interval '9 days 3 hours',35,70,'00000000-0000-4000-8800-000000000301');
RESET ROLE;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims','{"role":"service_role"}',true),set_config('request.jwt.claim.sub','',true);
DO $$DECLARE q jsonb;b jsonb;c uuid:='00000000-0000-4000-8000-000000000304';out_at timestamptz:=date_trunc('day',now())+interval '9 days 3 hours';back_at timestamptz:=out_at+interval '5 hours';
 stops jsonb:='[{"address":"Fixture Stop 1","place_id":"fixture-1","latitude":29.004,"longitude":78.006},{"address":"Fixture Stop 2","place_id":"fixture-2","latitude":29.004,"longitude":78.024}]';
BEGIN
 q:=public.quote_personal_round_trip_server(c,'sedan','QA Round A','QA Round B',out_at,back_at,35,31,70,60,29.005,78.005,29.005,78.025);
 BEGIN PERFORM public.book_personal_round_trip_server(c,'sedan','QA Round A','QA Round B',out_at,back_at,35,31,70,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified',stops||'[{"address":"Third stop","place_id":"fixture-3","latitude":29.004,"longitude":78.006}]'::jsonb,(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);RAISE EXCEPTION 'Third stop allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='Third stop allowed' THEN RAISE; END IF; END;
 BEGIN PERFORM public.book_personal_round_trip_server(c,'sedan','QA Round A','QA Round B',out_at,back_at,35,31,70,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified',jsonb_set(stops,'{1,latitude}','0'),(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);RAISE EXCEPTION 'Unverified stop allowed';EXCEPTION WHEN raise_exception THEN IF SQLERRM='Unverified stop allowed' THEN RAISE; END IF;END;
 b:=public.book_personal_round_trip_server(c,'sedan','QA Round A','QA Round B',out_at,back_at,35,31,70,60,29.005,78.005,29.005,78.025,'fixture-a','fixture-b','openrouteservice_server_verified',stops,(q->>'availability_id')::uuid,(q->>'total_fare')::numeric);
 IF b->>'bookingId' IS NULL OR (b->'fareQuote'->'round_trip'->>'outbound_distance_km')::numeric<>35 OR (b->'fareQuote'->'round_trip'->>'return_distance_km')::numeric<>31 OR (b->'fareQuote'->>'total_fare')::numeric<>(q->>'total_fare')::numeric THEN RAISE EXCEPTION 'Both-way quote/booking changed';END IF;
 PERFORM set_config('dsafar.fixture.two_stop_booking',b->>'bookingId',true);
END$$;
RESET ROLE;
DO $$BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.bookings WHERE id=current_setting('dsafar.fixture.two_stop_booking')::uuid AND jsonb_array_length(route_stops)=2 AND route_stops->0->>'address'='Fixture Stop 1' AND route_stops->1->>'address'='Fixture Stop 2' AND fare_quote=(fare_snapshot->>'total_fare')::numeric) THEN RAISE EXCEPTION 'Ordered stops or fare snapshot missing';END IF;
END$$;
SELECT 'PASS: actual staging Personal two-stop reservation, stored stop order, third and unverified stops denied, both-way fare and separate direct return distance' AS personal_stops_qa;

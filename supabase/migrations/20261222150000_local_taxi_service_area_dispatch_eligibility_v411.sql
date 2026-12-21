-- v411: Enforce saved Driver service-area eligibility in Local Taxi dispatch and Sharing pickup.
-- Keep Outstation Personal dispatch independent of the Local/Sharing service-area whitelist.
-- Branch-only migration. Do not apply to live Supabase without separate approval.

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.customer_quote_nearest_driver_taxi_fare(double precision,double precision,text,text,numeric,text)'::regprocedure) INTO v_def;
  v_def:=replace(v_def,'customer_quote_nearest_driver_taxi_fare(','customer_quote_nearest_local_taxi_driver_fare(');
  v_old := 'AND v.rto_fare_category IS NOT NULL AND p.updated_at>now()-interval ''2 minutes''';
  v_new := v_old || ' AND p.district IS NOT NULL AND p.district_verified_at>now()-interval ''2 minutes''' || chr(10) ||
    ' AND EXISTS (SELECT 1 FROM unnest(coalesce(dp.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' JOIN public.service_areas sa ON sa.id=selected.area_id AND sa.active=true' ||
    ' WHERE (cardinality(coalesce(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR selected.area_id=ANY(dp.admin_service_areas))' ||
    ' AND lower(trim(p_pickup)) LIKE ''%''||lower(sa.locality)||''%'')';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local nearest-driver quote eligibility anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;
REVOKE ALL ON FUNCTION public.customer_quote_nearest_local_taxi_driver_fare(double precision,double precision,text,text,numeric,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_quote_nearest_local_taxi_driver_fare(double precision,double precision,text,text,numeric,text) TO authenticated;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.create_taxi_booking_with_quote_server(uuid,text,text,text,text,timestamptz,numeric,text,double precision,double precision,double precision,double precision,text,text)'::regprocedure) INTO v_def;
  IF position('public.customer_quote_nearest_driver_taxi_fare(' in v_def)=0 THEN RAISE EXCEPTION 'Local booking writer nearest-driver quote call not found'; END IF;
  v_def:=replace(v_def,'public.customer_quote_nearest_driver_taxi_fare(','public.customer_quote_nearest_local_taxi_driver_fare(');
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO v_def;
  v_old := 'and p.updated_at>now()-interval ''2 minutes'' and p.district is not null';
  v_new := v_old || chr(10) ||
    '          and exists (select 1 from public.driver_profiles area_driver' ||
    ' cross join lateral unnest(coalesce(area_driver.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' join public.service_areas sa on sa.id=selected.area_id and sa.active=true' ||
    ' where area_driver.user_id=dp.user_id' ||
    ' and (cardinality(coalesce(area_driver.admin_service_areas,ARRAY[]::uuid[]))=0 or selected.area_id=any(area_driver.admin_service_areas))' ||
    ' and lower(trim(sa.locality))=lower(trim(v_booking.fare_snapshot->>''pickup_locality''))' ||
    ' and (nullif(v_booking.fare_snapshot->>''district'','''') is null or lower(trim(sa.district))=lower(trim(v_booking.fare_snapshot->>''district''))))';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch re-scan service-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := 'and p.district is not null' || chr(10) || '        and not exists (';
  v_new := 'and p.district is not null' || chr(10) ||
    '        and exists (select 1 from public.driver_profiles area_driver' ||
    ' cross join lateral unnest(coalesce(area_driver.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' join public.service_areas sa on sa.id=selected.area_id and sa.active=true' ||
    ' where area_driver.user_id=v_driver' ||
    ' and (cardinality(coalesce(area_driver.admin_service_areas,ARRAY[]::uuid[]))=0 or selected.area_id=any(area_driver.admin_service_areas))' ||
    ' and lower(trim(sa.locality))=lower(trim(v_booking.fare_snapshot->>''pickup_locality''))' ||
    ' and (nullif(v_booking.fare_snapshot->>''district'','''') is null or lower(trim(sa.district))=lower(trim(v_booking.fare_snapshot->>''district''))))' ||
    chr(10) || '        and not exists (';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch candidate revalidation service-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) INTO v_def;
  v_old := 'and p.district is not null';
  v_new := v_old || chr(10) ||
    '      and exists (select 1 from public.driver_profiles area_driver' ||
    ' cross join lateral unnest(coalesce(area_driver.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' join public.service_areas sa on sa.id=selected.area_id and sa.active=true' ||
    ' where area_driver.user_id=dp.user_id' ||
    ' and (cardinality(coalesce(area_driver.admin_service_areas,ARRAY[]::uuid[]))=0 or selected.area_id=any(area_driver.admin_service_areas))' ||
    ' and lower(trim(sa.locality))=lower(trim(new.fare_snapshot->>''pickup_locality''))' ||
    ' and (nullif(new.fare_snapshot->>''district'','''') is null or lower(trim(sa.district))=lower(trim(new.fare_snapshot->>''district''))))';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Dispatch start service-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_list_open_taxi_bookings()'::regprocedure) INTO v_def;
  v_old := '           and lower(v.category)=CASE WHEN lower(b.vehicle_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(b.vehicle_category) END' || chr(10) ||
    '       ))';
  v_new := '           and lower(v.category)=CASE WHEN lower(b.vehicle_category)=''innova_crysta'' THEN ''suv_muv'' ELSE lower(b.vehicle_category) END' || chr(10) ||
    '       )' || chr(10) ||
    '       and exists (select 1 from public.driver_profiles area_driver' ||
    ' cross join lateral unnest(coalesce(area_driver.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' join public.service_areas sa on sa.id=selected.area_id and sa.active=true' ||
    ' where area_driver.user_id=v_driver_id' ||
    ' and (cardinality(coalesce(area_driver.admin_service_areas,ARRAY[]::uuid[]))=0 or selected.area_id=any(area_driver.admin_service_areas))' ||
    ' and lower(trim(sa.locality))=lower(trim(b.fare_snapshot->>''pickup_locality''))' ||
    ' and (nullif(b.fare_snapshot->>''district'','''') is null or lower(trim(sa.district))=lower(trim(b.fare_snapshot->>''district''))))' ||
    chr(10) || '       ))';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Driver open-offer service-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_old := '    -- Local and Sharing Drivers are not restricted by Admin-assigned service-area arrays.' || chr(10) ||
    '    -- Revalidate an approved active vehicle of the booking category at acceptance time.';
  v_new := '    IF v_booking_type=''local'' AND NOT EXISTS (' ||
    ' SELECT 1 FROM public.driver_profiles area_driver' ||
    ' CROSS JOIN LATERAL unnest(coalesce(area_driver.service_areas,ARRAY[]::uuid[])) selected(area_id)' ||
    ' JOIN public.service_areas sa ON sa.id=selected.area_id AND sa.active=true' ||
    ' WHERE area_driver.user_id=v_driver_id' ||
    ' AND (cardinality(coalesce(area_driver.admin_service_areas,ARRAY[]::uuid[]))=0 OR selected.area_id=ANY(area_driver.admin_service_areas))' ||
    ' AND lower(trim(sa.locality))=lower(trim(v_pickup_locality))' ||
    ' AND (nullif(v_pickup_district,'''') IS NULL OR lower(trim(sa.district))=lower(trim(v_pickup_district)))' ||
    ' ) THEN RAISE EXCEPTION ''यह Local Taxi Offer आपके वर्तमान चुने हुए जिले/Service Area में नहीं है।''; END IF;' || chr(10) ||
    '    -- Revalidate an approved active vehicle of the booking category at acceptance time.';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Driver acceptance service-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.create_sharing_trip(uuid,text,text,timestamptz,integer,numeric,double precision,double precision,double precision,double precision,text,text,uuid)'::regprocedure) INTO v_def;
  v_old := '  IF lower(coalesce(v_area.area_type,'')) NOT IN (''hilly'',''plain'') THEN' || chr(10) ||
    '    RAISE EXCEPTION ''इस Pickup Service Area का Hilly/Plain वर्गीकरण Admin ने अभी सेट नहीं किया है'';' || chr(10) ||
    '  END IF;';
  v_new := v_old || chr(10) ||
    '  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=auth.uid()' ||
    ' AND v_area.id=ANY(coalesce(dp.service_areas,ARRAY[]::uuid[]))' ||
    ' AND (cardinality(coalesce(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR v_area.id=ANY(dp.admin_service_areas)))' ||
    ' THEN RAISE EXCEPTION ''Sharing Trip का Pickup जिला आपके चुने हुए Service Areas में शामिल नहीं है।''; END IF;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Sharing trip selected-area anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.customer_cancel_taxi_booking(uuid)'::regprocedure) INTO v_def;
  v_old := '  update public.bookings set status=''cancelled'' where id=p_booking_id;';
  v_new := '  update public.bookings set status=''cancelled'', fare_snapshot=coalesce(fare_snapshot,''{}''::jsonb)-''pending_driver_quote'' where id=p_booking_id;' || chr(10) ||
    '  update public.taxi_local_dispatch_sessions set status=''cancelled'',current_driver_id=null,offer_started_at=null,offer_expires_at=null,updated_at=now() where booking_id=p_booking_id;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Customer cancel dispatch cleanup anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.customer_respond_local_taxi_fare(uuid,boolean)'::regprocedure) INTO v_def;
  v_old := 'fare_snapshot=(coalesce(fare_snapshot,''{}''::jsonb)-''pending_driver_quote'') ||' || chr(10) ||
    '          jsonb_build_object(''final_driver_quote'',v_quote,''customer_fare_confirmed_at'',now()),';
  v_new := 'fare_snapshot=(coalesce(fare_snapshot,''{}''::jsonb)-''pending_driver_quote'') ||' || chr(10) ||
    '          jsonb_build_object(''final_driver_quote'',v_quote,' ||
    '''original_fare'',coalesce(nullif(v_quote->>''original_fare'','''')::numeric,(v_quote->>''total_fare'')::numeric),' ||
    '''discount_percent'',coalesce(nullif(v_quote->>''discount_percent'','''')::numeric,0),' ||
    '''discount_amount'',coalesce(nullif(v_quote->>''discount_amount'','''')::numeric,0),' ||
    '''customer_fare_confirmed_at'',now()),';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Customer final fare snapshot anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '    INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)' || chr(10) ||
    '    VALUES(p_booking_id,auth.uid(),''local_fare_confirmed'',';
  v_new := '    INSERT INTO public.notifications(user_id,title,body)' || chr(10) ||
    '    VALUES(v_driver,''Customer ने Local Taxi किराया स्वीकार किया'',' ||
    '''Customer ने आपका RTO Fare स्वीकार कर लिया है। अब Rides में जाकर Booking देखें।'');' || chr(10) || v_old;
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Customer confirmation notification anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  v_old := '  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)' || chr(10) ||
    '  VALUES(p_booking_id,auth.uid(),''local_fare_declined'',jsonb_build_object(''driver_id'',v_driver,''proposed_fare'',(v_quote->>''total_fare'')::numeric));' || chr(10) ||
    '  RETURN jsonb_build_object(''status'',''declined'',''message'',''अगला उपलब्ध Driver खोजा जा रहा है।'');';
  v_new := '  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)' || chr(10) ||
    '  VALUES(p_booking_id,auth.uid(),''local_fare_declined'',jsonb_build_object(''driver_id'',v_driver,''proposed_fare'',(v_quote->>''total_fare'')::numeric));' || chr(10) ||
    '  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)' || chr(10) ||
    '  VALUES(auth.uid(),''customer_declined_local_taxi_fare'',''booking'',p_booking_id,jsonb_build_object(''driver_id'',v_driver,''proposed_fare'',(v_quote->>''total_fare'')::numeric));' || chr(10) ||
    '  RETURN jsonb_build_object(''status'',''declined'',''message'',''अगला उपलब्ध Driver खोजा जा रहा है।'');';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Customer fare decline audit anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

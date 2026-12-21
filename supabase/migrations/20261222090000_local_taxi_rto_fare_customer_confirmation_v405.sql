-- v405: Local Taxi uses the accepted Driver's Admin-approved RTO fare class.
-- A changed fare is never imposed silently: Customer confirmation is required.
-- Branch-only migration. Do not apply to any live Supabase project without explicit approval.

-- Reserve a Driver while the Customer reviews a changed fare.
ALTER TABLE public.taxi_local_dispatch_sessions
  DROP CONSTRAINT IF EXISTS taxi_local_dispatch_sessions_status_check;
ALTER TABLE public.taxi_local_dispatch_sessions
  ADD CONSTRAINT taxi_local_dispatch_sessions_status_check
  CHECK (status IN ('queued','offering','fare_confirmation','accepted','no_drivers','cancelled'));

ALTER TABLE public.taxi_local_dispatch_attempts
  DROP CONSTRAINT IF EXISTS taxi_local_dispatch_attempts_response_check;
ALTER TABLE public.taxi_local_dispatch_attempts
  ADD CONSTRAINT taxi_local_dispatch_attempts_response_check
  CHECK (response IN ('offered','passed','timed_out','accepted','skipped','customer_declined','customer_timeout'));

DROP INDEX IF EXISTS public.taxi_local_dispatch_one_active_offer_per_driver_idx;
CREATE UNIQUE INDEX taxi_local_dispatch_one_active_offer_per_driver_idx
  ON public.taxi_local_dispatch_sessions(current_driver_id)
  WHERE status IN ('offering','fare_confirmation') AND current_driver_id IS NOT NULL;

-- A fare-confirmation reservation is still a busy Driver and must not receive
-- a second Local Taxi offer while the Customer is deciding.
DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.driver_advance_local_taxi_dispatch(uuid)'::regprocedure) INTO v_def;
  v_def := replace(v_def,
    'if v_session.status=''accepted'' or v_session.status=''cancelled'' then return v_session.status; end if;',
    'if v_session.status=''accepted'' or v_session.status=''cancelled'' then return v_session.status; end if;');
  v_def := replace(v_def,
    '     where booking_id=p_booking_id;' || chr(10) ||
    '    return ''cancelled'';' || chr(10) ||
    '  end if;',
    '     where booking_id=p_booking_id;' || chr(10) ||
    '    return ''cancelled'';' || chr(10) ||
    '  end if;' || chr(10) ||
    '  if v_session.status=''fare_confirmation'' and v_session.offer_expires_at>now() then return ''fare_confirmation''; end if;' || chr(10) ||
    '  if v_session.status=''fare_confirmation'' and v_session.offer_expires_at<=now() then' || chr(10) ||
    '    update public.taxi_local_dispatch_attempts set response=''customer_timeout'',responded_at=now()' || chr(10) ||
    '    where booking_id=p_booking_id and driver_id=v_session.current_driver_id and response=''offered'';' || chr(10) ||
    '    update public.bookings set fare_snapshot=coalesce(fare_snapshot,''{}''::jsonb)-''pending_driver_quote''' || chr(10) ||
    '    where id=p_booking_id;' || chr(10) ||
    '    update public.taxi_local_dispatch_sessions set current_index=current_index+1,current_driver_id=null,' || chr(10) ||
    '      offer_started_at=null,offer_expires_at=null,status=''queued'',updated_at=now()' || chr(10) ||
    '    where booking_id=p_booking_id returning * into v_session;' || chr(10) ||
    '  end if;');
  v_def := replace(v_def, 'other_offer.status=''offering''',
    'other_offer.status IN (''offering'',''fare_confirmation'')');
  IF position('v_session.status=''fare_confirmation''' in v_def)=0 THEN
    RAISE EXCEPTION 'Could not safely add fare-confirmation expiry to Local Taxi dispatch';
  END IF;
  EXECUTE v_def;
END $$;

DO $$
DECLARE v_def text;
BEGIN
  SELECT pg_get_functiondef('public.start_local_taxi_dispatch_after_booking()'::regprocedure) INTO v_def;
  v_def := replace(v_def, 'other_offer.status=''offering''',
    'other_offer.status IN (''offering'',''fare_confirmation'')');
  EXECUTE v_def;
END $$;

CREATE OR REPLACE FUNCTION public.driver_advance_expired_local_taxi_dispatches()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE v_id uuid; v_count integer:=0;
BEGIN
  FOR v_id IN
    SELECT booking_id FROM public.taxi_local_dispatch_sessions
    WHERE (status IN ('offering','fare_confirmation') AND offer_expires_at<=now())
       OR (status='no_drivers' AND updated_at<=now()-interval '10 seconds')
    ORDER BY coalesce(offer_expires_at,updated_at)
    LIMIT 100
  LOOP
    PERFORM public.driver_advance_local_taxi_dispatch(v_id);
    v_count:=v_count+1;
  END LOOP;
  RETURN v_count;
END;
$$;

-- Patch the current acceptance routine without dropping its existing approval,
-- subscription, schedule-overlap, vehicle and advisory-lock checks.
DO $$
DECLARE v_def text; v_old text; v_new text;
BEGIN
  SELECT pg_get_functiondef('public.driver_accept_taxi_booking(uuid)'::regprocedure) INTO v_def;

  v_old := '  v_sub public.driver_subscriptions%ROWTYPE;';
  v_new := '  v_sub public.driver_subscriptions%ROWTYPE;' || chr(10) ||
    '  v_fare_snapshot jsonb;' || chr(10) ||
    '  v_rto_fare_category text;' || chr(10) ||
    '  v_ac_type text;' || chr(10) ||
    '  v_fare_key text;' || chr(10) ||
    '  v_local_terrain text;' || chr(10) ||
    '  v_local_rate numeric;' || chr(10) ||
    '  v_local_base numeric;' || chr(10) ||
    '  v_local_minimum numeric;' || chr(10) ||
    '  v_local_total numeric;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Driver acceptance declaration anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '    SELECT v.id INTO v_vehicle_id' || chr(10) ||
    '    FROM public.vehicles v' || chr(10) ||
    '    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status=''approved''' || chr(10) ||
    '      AND (v_category IS NULL OR lower(v.category)=lower(v_category))' || chr(10) ||
    '    ORDER BY v.created_at ASC LIMIT 1;';
  v_new := '    SELECT v.id,v.rto_fare_category,v.ac_type INTO v_vehicle_id,v_rto_fare_category,v_ac_type' || chr(10) ||
    '    FROM public.vehicles v' || chr(10) ||
    '    WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status=''approved''' || chr(10) ||
    '      AND (v_category IS NULL OR lower(v.category)=lower(v_category))' || chr(10) ||
    '    ORDER BY v.created_at ASC LIMIT 1;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Local approved vehicle lookup anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '  SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver_id FOR UPDATE;';
  v_new := '  SELECT fare_snapshot INTO v_fare_snapshot FROM public.bookings WHERE id=p_booking_id;' || chr(10) || v_old;
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Driver subscription lookup anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);

  v_old := '  UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status=''accepted''' || chr(10) ||
    '  WHERE id=p_booking_id AND status=''pending'' AND driver_id IS NULL;';
  v_new := $patch$
  IF v_booking_type='local' THEN
    v_fare_key := CASE v_rto_fare_category
      WHEN 'sadharan' THEN CASE WHEN v_ac_type='ac' THEN 'sadharan_ac' ELSE 'sadharan_non_ac' END
      WHEN 'deluxe' THEN CASE WHEN v_ac_type='ac' THEN 'deluxe_ac' ELSE 'deluxe_non_ac' END
      WHEN 'luxury' THEN 'luxury_non_ac'
      WHEN 'super_luxury' THEN 'super_luxury_non_ac'
      ELSE NULL
    END;
    IF v_fare_key IS NULL THEN
      RAISE EXCEPTION 'Admin approval में इस Driver के Vehicle का RTO Fare Class/AC Type पूरा नहीं है।';
    END IF;
    v_local_terrain := lower(coalesce(v_fare_snapshot->>'terrain',v_fare_snapshot->>'area_type',''));
    IF v_local_terrain NOT IN ('hilly','plain') THEN
      RAISE EXCEPTION 'Pickup का Admin Hilly/Plain Fare Classification उपलब्ध नहीं है।';
    END IF;
    SELECT fr.per_km,fr.base_fare,fr.minimum_fare
      INTO v_local_rate,v_local_base,v_local_minimum
    FROM public.fare_rules fr
    WHERE fr.active=true AND fr.area_type=v_local_terrain
      AND lower(fr.vehicle_category)=v_fare_key AND fr.active_from<=now()
    ORDER BY fr.active_from DESC,fr.created_at DESC LIMIT 1;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Admin ने % क्षेत्र के लिए % Fare Rule सक्रिय नहीं किया है।',v_local_terrain,v_fare_key;
    END IF;
    v_local_total := round(greatest(v_local_minimum,v_local_base+(coalesce(v_booking_distance_km,0)*v_local_rate)),2);

    IF abs(v_local_total-coalesce((SELECT b.fare_quote FROM public.bookings b WHERE b.id=p_booking_id),0)) > 0.01 THEN
      UPDATE public.bookings
      SET fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb) || jsonb_build_object(
        'pending_driver_quote',jsonb_build_object(
          'driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
          'rto_fare_category',v_rto_fare_category,'ac_type',v_ac_type,
          'fare_key',v_fare_key,'terrain',v_local_terrain,
          'base_fare',v_local_base,'per_km_rate',v_local_rate,
          'minimum_fare',v_local_minimum,'distance_km',v_booking_distance_km,
          'total_fare',v_local_total,'quoted_at',now(),
          'expires_at',now()+interval '2 minutes'
        )
      )
      WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
      IF NOT FOUND THEN RAISE EXCEPTION 'Booking changed while preparing Customer fare confirmation'; END IF;
      UPDATE public.taxi_local_dispatch_sessions
      SET status='fare_confirmation',offer_started_at=now(),
          offer_expires_at=now()+interval '2 minutes',updated_at=now()
      WHERE booking_id=p_booking_id AND current_driver_id=v_driver_id AND status='offering';
      IF NOT FOUND THEN RAISE EXCEPTION 'Local Taxi Driver offer expired before fare confirmation'; END IF;
      INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
      VALUES(p_booking_id,v_driver_id,'local_fare_confirmation_requested',
        jsonb_build_object('estimated_fare',(v_fare_snapshot->>'total_fare'),
          'proposed_fare',v_local_total,'fare_key',v_fare_key,'terrain',v_local_terrain,
          'confirmation_expires_at',now()+interval '2 minutes'));
      RETURN true;
    END IF;

    UPDATE public.bookings
    SET fare_quote=v_local_total,
        fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb) || jsonb_build_object(
          'final_driver_quote',jsonb_build_object('driver_id',v_driver_id,'vehicle_id',v_vehicle_id,
            'rto_fare_category',v_rto_fare_category,'ac_type',v_ac_type,'fare_key',v_fare_key,
            'terrain',v_local_terrain,'base_fare',v_local_base,'per_km_rate',v_local_rate,
            'minimum_fare',v_local_minimum,'distance_km',v_booking_distance_km,
            'total_fare',v_local_total,'quoted_at',now())
        )
    WHERE id=p_booking_id;
  END IF;

  UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted'
  WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
$patch$;
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Driver booking assignment anchor not found'; END IF;
  v_def:=replace(v_def,v_old,v_new);
  EXECUTE v_def;
END $$;

CREATE OR REPLACE FUNCTION public.customer_respond_local_taxi_fare(
  p_booking_id uuid,
  p_accept boolean
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE
  v_booking public.bookings%ROWTYPE;
  v_session public.taxi_local_dispatch_sessions%ROWTYPE;
  v_quote jsonb;
  v_driver uuid;
  v_vehicle uuid;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  IF p_accept IS NULL THEN RAISE EXCEPTION 'Fare confirmation choice is required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_booking_id::text,1));
  SELECT * INTO v_booking FROM public.bookings
  WHERE id=p_booking_id AND customer_id=auth.uid()
  FOR UPDATE;
  IF NOT FOUND OR v_booking.booking_type<>'local' THEN RAISE EXCEPTION 'Local Taxi booking not found'; END IF;
  SELECT * INTO v_session FROM public.taxi_local_dispatch_sessions
  WHERE booking_id=p_booking_id FOR UPDATE;
  IF NOT FOUND OR v_session.status<>'fare_confirmation' THEN
    RAISE EXCEPTION 'इस Booking के लिए Fare Confirmation अब Pending नहीं है।';
  END IF;
  v_quote := coalesce(v_booking.fare_snapshot->'pending_driver_quote','{}'::jsonb);
  v_driver := nullif(v_quote->>'driver_id','')::uuid;
  v_vehicle := nullif(v_quote->>'vehicle_id','')::uuid;
  IF v_driver IS NULL OR v_vehicle IS NULL THEN RAISE EXCEPTION 'Pending Driver Fare Quote उपलब्ध नहीं है।'; END IF;

  IF v_session.offer_expires_at<=now() OR nullif(v_quote->>'expires_at','')::timestamptz<=now() THEN
    PERFORM public.driver_advance_local_taxi_dispatch(p_booking_id);
    RETURN jsonb_build_object('status','expired','message','Fare confirmation का समय समाप्त हो गया; अगला Driver खोजा जा रहा है।');
  END IF;

  IF p_accept THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.driver_profiles dp JOIN public.vehicles v ON v.driver_id=dp.user_id
      WHERE dp.user_id=v_driver AND dp.verification_status='approved' AND dp.online=true
        AND v.id=v_vehicle AND v.active=true AND v.verification_status='approved'
    ) THEN RAISE EXCEPTION 'Driver या Vehicle की Approval बदल गई है; अगला Driver खोजें।'; END IF;
    UPDATE public.bookings
    SET driver_id=v_driver,vehicle_id=v_vehicle,
        fare_quote=(v_quote->>'total_fare')::numeric,
        fare_snapshot=(coalesce(fare_snapshot,'{}'::jsonb)-'pending_driver_quote') ||
          jsonb_build_object('final_driver_quote',v_quote,'customer_fare_confirmed_at',now()),
        status='accepted'
    WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Booking अब Fare Confirmation के लिए उपलब्ध नहीं है।'; END IF;
    UPDATE public.taxi_local_dispatch_attempts
    SET response='accepted',responded_at=now()
    WHERE booking_id=p_booking_id AND driver_id=v_driver AND response='offered';
    UPDATE public.taxi_local_dispatch_sessions
    SET status='accepted',current_driver_id=null,offer_expires_at=null,updated_at=now()
    WHERE booking_id=p_booking_id AND current_driver_id=v_driver;
    INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
    VALUES(p_booking_id,auth.uid(),'local_fare_confirmed',jsonb_build_object('driver_id',v_driver,'vehicle_id',v_vehicle,'fare_quote',(v_quote->>'total_fare')::numeric));
    INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
    VALUES(auth.uid(),'customer_confirmed_local_taxi_fare','booking',p_booking_id,
      jsonb_build_object('driver_id',v_driver,'vehicle_id',v_vehicle,'fare_quote',(v_quote->>'total_fare')::numeric));
    RETURN jsonb_build_object('status','accepted','fare_quote',(v_quote->>'total_fare')::numeric);
  END IF;

  UPDATE public.taxi_local_dispatch_attempts
  SET response='customer_declined',responded_at=now()
  WHERE booking_id=p_booking_id AND driver_id=v_driver AND response='offered';
  UPDATE public.bookings
  SET fare_snapshot=coalesce(fare_snapshot,'{}'::jsonb)-'pending_driver_quote'
  WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
  UPDATE public.taxi_local_dispatch_sessions
  SET status='queued',current_index=current_index+1,current_driver_id=null,
      offer_started_at=null,offer_expires_at=null,updated_at=now()
  WHERE booking_id=p_booking_id AND current_driver_id=v_driver;
  PERFORM public.driver_advance_local_taxi_dispatch(p_booking_id);
  INSERT INTO public.booking_events(booking_id,actor_id,event_type,details)
  VALUES(p_booking_id,auth.uid(),'local_fare_declined',jsonb_build_object('driver_id',v_driver,'proposed_fare',(v_quote->>'total_fare')::numeric));
  RETURN jsonb_build_object('status','declined','message','अगला उपलब्ध Driver खोजा जा रहा है।');
END;
$$;

CREATE OR REPLACE FUNCTION public.driver_get_my_local_taxi_acceptance_status(p_booking_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE v_booking public.bookings%ROWTYPE; v_session public.taxi_local_dispatch_sessions%ROWTYPE;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
  SELECT * INTO v_booking FROM public.bookings WHERE id=p_booking_id FOR SHARE;
  IF NOT FOUND OR v_booking.booking_type<>'local' THEN
    RETURN jsonb_build_object('status','accepted','fare_confirmation_required',false);
  END IF;
  SELECT * INTO v_session FROM public.taxi_local_dispatch_sessions WHERE booking_id=p_booking_id;
  IF v_session.current_driver_id=auth.uid() AND v_session.status='fare_confirmation' THEN
    RETURN jsonb_build_object('status','fare_confirmation','fare_confirmation_required',true,
      'proposed_fare',(v_booking.fare_snapshot->'pending_driver_quote'->>'total_fare')::numeric,
      'expires_at',v_session.offer_expires_at);
  END IF;
  IF v_booking.driver_id=auth.uid() AND v_booking.status='accepted' THEN
    RETURN jsonb_build_object('status','accepted','fare_confirmation_required',false);
  END IF;
  RETURN jsonb_build_object('status','not_assigned','fare_confirmation_required',false);
END;
$$;

REVOKE ALL ON FUNCTION public.customer_respond_local_taxi_fare(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.customer_respond_local_taxi_fare(uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.driver_get_my_local_taxi_acceptance_status(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_get_my_local_taxi_acceptance_status(uuid) TO authenticated;

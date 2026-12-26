-- Signaling only; no PSTN, provider media, public personal numbers or real calls.
-- Direct table grants remain revoked; authenticated wrappers derive the two existing booking participants.
CREATE OR REPLACE FUNCTION private.hotel_call_other_party(p_group uuid,p_actor uuid)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT CASE WHEN b.customer_id=p_actor THEN h.owner_id ELSE b.customer_id END
 FROM public.hotel_booking_groups b JOIN public.hotels h ON h.id=b.hotel_id
 WHERE b.id=p_group AND (b.customer_id=p_actor OR h.owner_id=p_actor)
 AND b.booking_status IN ('pending','confirmed')
 AND (b.booking_status<>'pending' OR b.hold_expires_at IS NULL OR b.hold_expires_at>now())
 AND EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=p_actor AND p.account_status='active')
 AND EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=CASE WHEN b.customer_id=p_actor THEN h.owner_id ELSE b.customer_id END AND p.account_status='active')
$$;
REVOKE ALL ON FUNCTION private.hotel_call_other_party(uuid,uuid) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION private.start_hotel_voice_call(p_group uuid)
RETURNS public.hotel_booking_calls LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); other uuid; row public.hotel_booking_calls%ROWTYPE;
BEGIN
 other:=private.hotel_call_other_party(p_group,u);
 IF u IS NULL OR other IS NULL OR other=u THEN RAISE EXCEPTION 'Call booking permission required' USING ERRCODE='42501';END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('dsafar:hotelcall:'||p_group::text,0));
 SELECT * INTO row FROM public.hotel_booking_calls c WHERE c.booking_group_id=p_group AND c.status IN ('ringing','accepted') ORDER BY c.created_at DESC LIMIT 1 FOR UPDATE;
 IF FOUND THEN
  IF row.status='ringing' AND row.created_at<now()-interval '60 seconds' THEN
    UPDATE public.hotel_booking_calls SET status='missed',ended_at=now() WHERE id=row.id;
  ELSE RETURN row; END IF;
 END IF;
 IF EXISTS(SELECT 1 FROM public.hotel_booking_calls c WHERE c.booking_group_id=p_group AND c.created_at>now()-interval '15 seconds') THEN RAISE EXCEPTION 'Wait before starting another call';END IF;
 INSERT INTO public.hotel_booking_calls(booking_group_id,caller_id,callee_id,status) VALUES(p_group,u,other,'ringing') RETURNING * INTO row;
 RETURN row;
END $$;
CREATE OR REPLACE FUNCTION private.update_hotel_voice_call(p_call uuid,p_status text)
RETURNS public.hotel_booking_calls LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); c public.hotel_booking_calls%ROWTYPE; other uuid;
BEGIN
 SELECT * INTO c FROM public.hotel_booking_calls WHERE id=p_call FOR UPDATE;
 IF NOT FOUND OR u IS NULL OR u NOT IN(c.caller_id,c.callee_id) THEN RAISE EXCEPTION 'Call permission required' USING ERRCODE='42501';END IF;
 other:=private.hotel_call_other_party(c.booking_group_id,u);
 IF other IS NULL OR other NOT IN(c.caller_id,c.callee_id) THEN RAISE EXCEPTION 'Call booking closed' USING ERRCODE='42501';END IF;
 IF c.status=p_status THEN RETURN c;END IF;
 IF c.status NOT IN ('ringing','accepted') THEN RAISE EXCEPTION 'Call already ended';END IF;
 IF p_status IN ('accepted','rejected') AND (c.status<>'ringing' OR u<>c.callee_id OR c.created_at<now()-interval '60 seconds') THEN RAISE EXCEPTION 'Only recipient may answer an active ring';END IF;
 IF p_status='missed' AND (c.status<>'ringing' OR c.created_at>=now()-interval '60 seconds') THEN RAISE EXCEPTION 'Call not timed out';END IF;
 IF p_status NOT IN ('accepted','rejected','ended','missed','failed') THEN RAISE EXCEPTION 'Invalid call transition';END IF;
 UPDATE public.hotel_booking_calls SET status=p_status,answered_at=CASE WHEN p_status='accepted' THEN now() ELSE answered_at END,
 ended_at=CASE WHEN p_status IN ('rejected','ended','missed','failed') THEN now() ELSE ended_at END WHERE id=p_call RETURNING * INTO c;
 RETURN c;
END $$;
CREATE OR REPLACE FUNCTION private.send_hotel_voice_signal(p_call uuid,p_type text,p_payload jsonb)
RETURNS public.hotel_booking_call_signals LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u uuid:=auth.uid(); c public.hotel_booking_calls%ROWTYPE;recipient uuid;sig public.hotel_booking_call_signals%ROWTYPE;
BEGIN
 SELECT * INTO c FROM public.hotel_booking_calls WHERE id=p_call FOR UPDATE;
 IF NOT FOUND OR u IS NULL OR u NOT IN(c.caller_id,c.callee_id) THEN RAISE EXCEPTION 'Call permission required' USING ERRCODE='42501';END IF;
 recipient:=private.hotel_call_other_party(c.booking_group_id,u);
 IF recipient IS NULL OR recipient<>(CASE WHEN u=c.caller_id THEN c.callee_id ELSE c.caller_id END) THEN RAISE EXCEPTION 'Call booking closed' USING ERRCODE='42501';END IF;
 IF c.status NOT IN ('ringing','accepted') OR (c.status='ringing' AND c.created_at<now()-interval '60 seconds') THEN RAISE EXCEPTION 'Call closed';END IF;
 IF p_type NOT IN ('offer','answer','ice_candidate','hangup') OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object' OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'Invalid call signal';END IF;
 IF (p_type='offer' AND u<>c.caller_id) OR (p_type='answer' AND (u<>c.callee_id OR c.status<>'accepted')) THEN RAISE EXCEPTION 'Invalid offer/answer participant' USING ERRCODE='42501';END IF;
 IF (SELECT count(*) FROM public.hotel_booking_call_signals s WHERE s.call_id=c.id AND s.sender_id=u AND s.created_at>now()-interval '10 seconds')>=60 THEN RAISE EXCEPTION 'Signal rate limit';END IF;
 INSERT INTO public.hotel_booking_call_signals(call_id,sender_id,recipient_id,signal_type,payload) VALUES(c.id,u,recipient,p_type,p_payload) RETURNING * INTO sig;
 RETURN sig;
END $$;
CREATE OR REPLACE FUNCTION private.read_hotel_voice_signals(p_call uuid,p_after bigint DEFAULT 0)
RETURNS SETOF public.hotel_booking_call_signals LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE c public.hotel_booking_calls%ROWTYPE;u uuid:=auth.uid();
BEGIN
 SELECT * INTO c FROM public.hotel_booking_calls WHERE id=p_call;
 IF NOT FOUND OR u IS NULL OR u NOT IN(c.caller_id,c.callee_id) OR private.hotel_call_other_party(c.booking_group_id,u) IS NULL THEN RAISE EXCEPTION 'Call permission required' USING ERRCODE='42501';END IF;
 RETURN QUERY SELECT * FROM public.hotel_booking_call_signals s WHERE s.call_id=c.id AND s.recipient_id=u AND s.id>coalesce(p_after,0) ORDER BY s.id LIMIT 100;
END $$;
CREATE OR REPLACE FUNCTION private.read_hotel_voice_call(p_call uuid)
RETURNS public.hotel_booking_calls LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE c public.hotel_booking_calls%ROWTYPE;u uuid:=auth.uid();
BEGIN
 SELECT * INTO c FROM public.hotel_booking_calls WHERE id=p_call;
 IF NOT FOUND OR u IS NULL OR u NOT IN(c.caller_id,c.callee_id) OR private.hotel_call_other_party(c.booking_group_id,u) IS NULL THEN RAISE EXCEPTION 'Call permission required' USING ERRCODE='42501';END IF;
 RETURN c;
END $$;
CREATE OR REPLACE FUNCTION private.list_incoming_hotel_voice_calls()
RETURNS SETOF public.hotel_booking_calls LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT c.* FROM public.hotel_booking_calls c WHERE c.callee_id=auth.uid() AND c.status='ringing' AND c.created_at>now()-interval '60 seconds' AND private.hotel_call_other_party(c.booking_group_id,auth.uid())=c.caller_id ORDER BY c.created_at DESC LIMIT 20
$$;
REVOKE ALL ON FUNCTION private.start_hotel_voice_call(uuid),private.update_hotel_voice_call(uuid,text),private.send_hotel_voice_signal(uuid,text,jsonb),private.read_hotel_voice_signals(uuid,bigint),private.read_hotel_voice_call(uuid),private.list_incoming_hotel_voice_calls() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.start_hotel_voice_call(uuid),private.update_hotel_voice_call(uuid,text),private.send_hotel_voice_signal(uuid,text,jsonb),private.read_hotel_voice_signals(uuid,bigint),private.read_hotel_voice_call(uuid),private.list_incoming_hotel_voice_calls() TO authenticated;
CREATE OR REPLACE FUNCTION public.start_hotel_voice_call(p_group uuid)
RETURNS public.hotel_booking_calls LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT private.start_hotel_voice_call(p_group) $$;
CREATE OR REPLACE FUNCTION public.update_hotel_voice_call(p_call uuid,p_status text)
RETURNS public.hotel_booking_calls LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT private.update_hotel_voice_call(p_call,p_status) $$;
CREATE OR REPLACE FUNCTION public.send_hotel_voice_signal(p_call uuid,p_type text,p_payload jsonb)
RETURNS public.hotel_booking_call_signals LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT private.send_hotel_voice_signal(p_call,p_type,p_payload) $$;
CREATE OR REPLACE FUNCTION public.read_hotel_voice_signals(p_call uuid,p_after bigint DEFAULT 0)
RETURNS SETOF public.hotel_booking_call_signals LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT * FROM private.read_hotel_voice_signals(p_call,p_after) $$;
CREATE OR REPLACE FUNCTION public.read_hotel_voice_call(p_call uuid)
RETURNS public.hotel_booking_calls LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT private.read_hotel_voice_call(p_call) $$;
CREATE OR REPLACE FUNCTION public.list_incoming_hotel_voice_calls()
RETURNS SETOF public.hotel_booking_calls LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT * FROM private.list_incoming_hotel_voice_calls() $$;
REVOKE ALL ON FUNCTION public.start_hotel_voice_call(uuid),public.update_hotel_voice_call(uuid,text),public.send_hotel_voice_signal(uuid,text,jsonb),public.read_hotel_voice_signals(uuid,bigint),public.read_hotel_voice_call(uuid),public.list_incoming_hotel_voice_calls() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.start_hotel_voice_call(uuid),public.update_hotel_voice_call(uuid,text),public.send_hotel_voice_signal(uuid,text,jsonb),public.read_hotel_voice_signals(uuid,bigint),public.read_hotel_voice_call(uuid),public.list_incoming_hotel_voice_calls() TO authenticated;

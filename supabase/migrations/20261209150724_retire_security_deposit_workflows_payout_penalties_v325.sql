-- v325: Retire operational security-deposit workflows; all penalties recover only from payouts.
CREATE OR REPLACE FUNCTION public.admin_apply_partner_penalty(p_user_id uuid,p_partner_type text,p_amount numeric,p_reason text,p_reference_id uuid DEFAULT NULL)
RETURNS TABLE(penalty_total numeric,security_deducted numeric,payout_or_balance_due numeric)
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
DECLARE v_valid boolean:=false;
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('finance') THEN RAISE EXCEPTION 'Finance permission required'; END IF;
 IF p_user_id IS NULL OR p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') OR p_amount IS NULL OR p_amount<=0 OR nullif(trim(p_reason),'') IS NULL OR length(trim(p_reason))<8 THEN RAISE EXCEPTION 'Valid partner, positive penalty and reason (at least 8 characters) are required'; END IF;
 IF p_partner_type='driver' THEN SELECT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=p_user_id) INTO v_valid;
 ELSIF p_partner_type='hotel_owner' THEN SELECT EXISTS(SELECT 1 FROM public.hotels WHERE owner_id=p_user_id) INTO v_valid;
 ELSE SELECT EXISTS(SELECT 1 FROM public.vehicles WHERE owner_id=p_user_id) INTO v_valid; END IF;
 IF NOT v_valid THEN RAISE EXCEPTION 'Partner record not found'; END IF;
 INSERT INTO public.partner_security_accounts(user_id,partner_type,security_balance,penalty_outstanding) VALUES(p_user_id,p_partner_type,0,0) ON CONFLICT(user_id,partner_type) DO NOTHING;
 UPDATE public.partner_security_accounts SET penalty_outstanding=penalty_outstanding+p_amount,updated_at=now() WHERE user_id=p_user_id AND partner_type=p_partner_type;
 INSERT INTO public.partner_financial_ledger(user_id,partner_type,entry_type,amount,reference_type,reference_id,description,metadata,created_by)
 VALUES(p_user_id,p_partner_type,'admin_penalty_outstanding_due',p_amount,'admin_penalty',p_reference_id,'Admin penalty to be recovered from future payout or settlement',jsonb_build_object('reason',trim(p_reason),'total_penalty',p_amount,'security_deducted',0),auth.uid());
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'admin_partner_penalty_applied',p_partner_type,p_user_id,jsonb_build_object('penalty',p_amount,'security_deducted',0,'payout_due',p_amount,'reason',trim(p_reason),'reference_id',p_reference_id));
 INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata) VALUES(p_user_id,'Penalty applied | जुर्माना लगाया गया','Admin ने ₹'||p_amount::text||' Penalty लगाई है। यह राशि अगली Payout / Settlement से adjust होगी। कारण: '||trim(p_reason),'partner_penalty',p_user_id,jsonb_build_object('partner_type',p_partner_type,'penalty',p_amount,'security_deducted',0,'payout_due',p_amount));
 RETURN QUERY SELECT p_amount,0::numeric,p_amount;
END; $$;
CREATE OR REPLACE FUNCTION public.driver_cancel_sharing_trip_emergency(p_trip_id uuid,p_emergency_reason text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
DECLARE v_status text; v_departure timestamptz; v_total_amount numeric(12,2):=0; v_penalty numeric(12,2):=0; v_payout_due numeric(12,2):=0; v_confirmed_bookings integer:=0; v_confirmed_seats integer:=0;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF nullif(trim(p_emergency_reason),'') IS NULL OR length(trim(p_emergency_reason))<8 THEN RAISE EXCEPTION 'Emergency cancellation reason (at least 8 characters) is required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles d WHERE d.user_id=auth.uid() AND d.verification_status='approved') THEN RAISE EXCEPTION 'Only approved drivers can cancel their Sharing Trip'; END IF;
 SELECT t.status,t.departure_at INTO v_status,v_departure FROM public.shared_taxi_trips t WHERE t.id=p_trip_id AND t.driver_id=auth.uid() FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Trip not found'; END IF;
 IF v_status<>'scheduled' OR v_departure<=now() THEN RAISE EXCEPTION 'Only a future scheduled trip can be emergency-cancelled'; END IF;
 SELECT coalesce(sum(b.amount),0),count(*)::integer,coalesce(sum(b.seats_booked),0)::integer INTO v_total_amount,v_confirmed_bookings,v_confirmed_seats FROM public.shared_taxi_bookings b WHERE b.trip_id=p_trip_id AND b.status='confirmed';
 v_penalty:=round(v_total_amount*0.70,2); v_payout_due:=v_penalty;
 INSERT INTO public.partner_security_accounts(user_id,partner_type,security_balance,penalty_outstanding) VALUES(auth.uid(),'driver',0,0) ON CONFLICT(user_id,partner_type) DO NOTHING;
 UPDATE public.partner_security_accounts SET penalty_outstanding=penalty_outstanding+v_payout_due,updated_at=now() WHERE user_id=auth.uid() AND partner_type='driver';
 UPDATE public.shared_taxi_trips SET status='cancelled',available_seats=total_seats,driver_cancellation_reason=trim(p_emergency_reason),driver_cancellation_penalty=v_penalty,driver_penalty_outstanding=v_payout_due,driver_cancelled_at=now() WHERE id=p_trip_id;
 IF v_payout_due>0 THEN INSERT INTO public.partner_financial_ledger(user_id,partner_type,entry_type,amount,reference_type,reference_id,description,metadata,created_by) VALUES(auth.uid(),'driver','driver_cancellation_penalty_payout_due',v_payout_due,'shared_taxi_trip',p_trip_id,'70% emergency cancellation penalty to be recovered from future driver payout or settlement',jsonb_build_object('total_confirmed_booking_amount',v_total_amount,'penalty_percent',70,'penalty_total',v_penalty,'security_debit',0,'reason',trim(p_emergency_reason)),auth.uid()); END IF;
 UPDATE public.shared_taxi_bookings SET status='cancelled' WHERE trip_id=p_trip_id AND status='confirmed';
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_emergency_sharing_trip_cancelled','shared_taxi_trip',p_trip_id,jsonb_build_object('reason',trim(p_emergency_reason),'confirmed_booking_amount',v_total_amount,'penalty_percent',70,'penalty_total',v_penalty,'security_debit',0,'payout_deduction_due',v_payout_due,'cancelled_bookings',v_confirmed_bookings,'cancelled_seats',v_confirmed_seats));
 INSERT INTO public.notifications(user_id,title,body,entity_type,entity_id,metadata) VALUES(auth.uid(),'Emergency cancellation penalty applied | आपातकालीन रद्द शुल्क','Trip रद्द हुई। Confirmed Booking ₹'||v_total_amount::text||' का 70% Penalty ₹'||v_penalty::text||' है। यह राशि अगली Payout / Settlement से adjust होगी।','shared_taxi_trip',p_trip_id,jsonb_build_object('penalty',v_penalty,'security_debit',0,'payout_due',v_payout_due));
 RETURN true;
END; $$;
CREATE OR REPLACE FUNCTION public.admin_get_partner_financial_ledger(p_partner_type text DEFAULT NULL,p_user_id uuid DEFAULT NULL,p_limit integer DEFAULT 200,p_offset integer DEFAULT 0)
RETURNS TABLE(ledger_id uuid,user_id uuid,partner_type text,entry_type text,amount numeric,reference_type text,reference_id uuid,description text,metadata jsonb,created_by uuid,created_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('finance') THEN RAISE EXCEPTION 'Finance permission required'; END IF;
 IF p_partner_type IS NOT NULL AND p_partner_type NOT IN ('driver','hotel_owner','vehicle_owner') THEN RAISE EXCEPTION 'Invalid partner type'; END IF;
 IF p_limit IS NULL OR p_limit<1 OR p_limit>500 OR p_offset IS NULL OR p_offset<0 THEN RAISE EXCEPTION 'Invalid pagination'; END IF;
 RETURN QUERY SELECT l.id,l.user_id,l.partner_type,l.entry_type,l.amount,l.reference_type,l.reference_id,l.description,l.metadata,l.created_by,l.created_at FROM public.partner_financial_ledger l WHERE (p_partner_type IS NULL OR l.partner_type=p_partner_type) AND (p_user_id IS NULL OR l.user_id=p_user_id) ORDER BY l.created_at DESC,l.id DESC LIMIT p_limit OFFSET p_offset;
END; $$;
CREATE OR REPLACE FUNCTION public.admin_get_partner_financial_summary()
RETURNS TABLE(user_id uuid,partner_type text,full_name text,phone text,security_balance numeric,penalty_outstanding numeric,total_security_deposits numeric,total_penalties numeric,total_penalty_security_debits numeric,total_payout_recoveries numeric,updated_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public','private','pg_temp' AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT private.admin_has_permission('finance') THEN RAISE EXCEPTION 'Finance permission required'; END IF;
 RETURN QUERY SELECT a.user_id,a.partner_type,p.full_name,p.phone,0::numeric,a.penalty_outstanding,0::numeric,coalesce(sum(l.amount) FILTER(WHERE l.entry_type IN ('driver_cancellation_penalty_security_debit','driver_cancellation_penalty_payout_due','admin_penalty_security_debit','admin_penalty_outstanding_due')),0),0::numeric,coalesce(sum(l.amount) FILTER(WHERE l.entry_type IN ('penalty_recovery_credit','admin_penalty_recovery_credit')),0),a.updated_at FROM public.partner_security_accounts a LEFT JOIN public.profiles p ON p.id=a.user_id LEFT JOIN public.partner_financial_ledger l ON l.user_id=a.user_id AND l.partner_type=a.partner_type GROUP BY a.user_id,a.partner_type,p.full_name,p.phone,a.penalty_outstanding,a.updated_at ORDER BY a.partner_type,p.full_name;
END; $$;
REVOKE ALL ON FUNCTION public.admin_get_security_deposit_settings() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.admin_record_partner_security_deposit(uuid,text,numeric,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.get_my_partner_security_status() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric,numeric) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.admin_set_security_deposit_settings(boolean,numeric,numeric) FROM PUBLIC,anon,authenticated;
UPDATE public.payment_gateway_settings SET collect_security_deposits=false,driver_deposit_enabled=false,hotel_owner_deposit_enabled=false,vehicle_owner_deposit_enabled=false WHERE id=true;

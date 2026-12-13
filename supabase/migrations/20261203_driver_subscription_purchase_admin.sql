-- Driver subscription purchase and Admin payment approval workflow.
-- This is a manual-verification flow until an online payment gateway is configured.
CREATE OR REPLACE FUNCTION public.driver_request_subscription(p_plan_id text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_user uuid:=auth.uid(); v_plan public.subscription_plans%ROWTYPE; v_subscription uuid; v_payment uuid;
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user AND verification_status='approved') THEN
   RAISE EXCEPTION 'Subscription केवल Admin-approved Driver खरीद सकता है।';
 END IF;
 SELECT * INTO v_plan FROM public.subscription_plans WHERE id=p_plan_id AND active=true;
 IF NOT FOUND THEN RAISE EXCEPTION 'Subscription plan उपलब्ध नहीं है।'; END IF;
 INSERT INTO public.driver_subscriptions(driver_id,status) VALUES(v_user,'inactive')
 ON CONFLICT(driver_id) DO UPDATE SET updated_at=now() RETURNING id INTO v_subscription;
 IF EXISTS(SELECT 1 FROM public.subscription_payments WHERE driver_id=v_user AND status IN('pending','under_review')) THEN
   RAISE EXCEPTION 'आपकी एक Subscription Payment Request पहले से Pending है। Admin approval का इंतज़ार करें।';
 END IF;
 INSERT INTO public.subscription_payments(driver_id,subscription_id,plan_id,amount_inr,provider,status,metadata)
 VALUES(v_user,v_subscription,p_plan_id,v_plan.price_inr,'manual','pending',jsonb_build_object('source','driver_app','verification_required',true)) RETURNING id INTO v_payment;
 INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details)
 VALUES(v_user,v_subscription,'payment_requested',jsonb_build_object('payment_id',v_payment,'plan_id',p_plan_id,'amount_inr',v_plan.price_inr));
 RETURN v_payment;
END; $$;
REVOKE ALL ON FUNCTION public.driver_request_subscription(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_request_subscription(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_list_driver_subscription_payments()
RETURNS TABLE(payment_id uuid,driver_id uuid,driver_name text,driver_phone text,plan_id text,plan_name text,amount_inr numeric,payment_status text,created_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN('owner','admin')) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;
 RETURN QUERY SELECT sp.id,sp.driver_id,COALESCE(pr.full_name,''),COALESCE(pr.phone,''),sp.plan_id,COALESCE(spl.name,sp.plan_id),sp.amount_inr,sp.status,sp.created_at
 FROM public.subscription_payments sp LEFT JOIN public.profiles pr ON pr.id=sp.driver_id LEFT JOIN public.subscription_plans spl ON spl.id=sp.plan_id
 WHERE sp.status IN('pending','under_review','paid','failed') ORDER BY sp.created_at DESC LIMIT 300;
END; $$;
REVOKE ALL ON FUNCTION public.admin_list_driver_subscription_payments() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_list_driver_subscription_payments() TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_review_driver_subscription_payment(p_payment_id uuid,p_decision text,p_admin_note text DEFAULT NULL)
RETURNS timestamptz LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_payment public.subscription_payments%ROWTYPE; v_plan public.subscription_plans%ROWTYPE; v_end timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN('owner','admin')) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;
 IF p_decision NOT IN('paid','failed') THEN RAISE EXCEPTION 'Decision must be paid or failed'; END IF;
 SELECT * INTO v_payment FROM public.subscription_payments WHERE id=p_payment_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Payment request not found'; END IF;
 IF v_payment.status NOT IN('pending','under_review') THEN RAISE EXCEPTION 'Payment request has already been reviewed'; END IF;
 IF p_decision='failed' THEN
   UPDATE public.subscription_payments SET status='failed',metadata=metadata||jsonb_build_object('admin_note',COALESCE(p_admin_note,''),'reviewed_by',auth.uid(),'reviewed_at',now()) WHERE id=p_payment_id;
   INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details) VALUES(v_payment.driver_id,v_payment.subscription_id,'payment_rejected',jsonb_build_object('payment_id',p_payment_id,'admin_note',COALESCE(p_admin_note,'')));
   RETURN NULL;
 END IF;
 SELECT * INTO v_plan FROM public.subscription_plans WHERE id=v_payment.plan_id AND active=true;
 IF NOT FOUND THEN RAISE EXCEPTION 'Plan is no longer active'; END IF;
 UPDATE public.driver_subscriptions SET plan_id=v_plan.id,status='active',current_period_start=CASE WHEN current_period_end>now() THEN current_period_start ELSE now() END,
   current_period_end=GREATEST(COALESCE(current_period_end,now()),now())+(v_plan.duration_days||' days')::interval,updated_at=now()
 WHERE driver_id=v_payment.driver_id RETURNING current_period_end INTO v_end;
 UPDATE public.subscription_payments SET status='paid',paid_at=now(),metadata=metadata||jsonb_build_object('admin_note',COALESCE(p_admin_note,''),'reviewed_by',auth.uid(),'reviewed_at',now()) WHERE id=p_payment_id;
 INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details) VALUES(v_payment.driver_id,v_payment.subscription_id,'subscription_activated',jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,'period_end',v_end));
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_subscription_payment_approved','driver',v_payment.driver_id,jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,'amount_inr',v_payment.amount_inr,'period_end',v_end));
 RETURN v_end;
END; $$;
REVOKE ALL ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) TO authenticated;

-- Trigger function is not an RPC endpoint; keep execution private while triggers continue to invoke it.
REVOKE ALL ON FUNCTION public.prevent_subscription_history_delete() FROM PUBLIC,anon,authenticated;

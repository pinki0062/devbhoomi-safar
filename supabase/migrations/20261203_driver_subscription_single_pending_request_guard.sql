-- A driver may have only one pending subscription payment request at a time.
CREATE OR REPLACE FUNCTION public.driver_request_subscription(p_plan_id text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_user uuid:=auth.uid(); v_plan public.subscription_plans%ROWTYPE; v_subscription uuid; v_payment uuid;
BEGIN
 IF v_user IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=v_user AND verification_status='approved') THEN RAISE EXCEPTION 'Subscription केवल Admin-approved Driver खरीद सकता है।'; END IF;
 SELECT * INTO v_plan FROM public.subscription_plans WHERE id=p_plan_id AND active=true;
 IF NOT FOUND THEN RAISE EXCEPTION 'Subscription plan उपलब्ध नहीं है।'; END IF;
 INSERT INTO public.driver_subscriptions(driver_id,status) VALUES(v_user,'inactive') ON CONFLICT(driver_id) DO UPDATE SET updated_at=now() RETURNING id INTO v_subscription;
 IF EXISTS(SELECT 1 FROM public.subscription_payments WHERE driver_id=v_user AND status IN('pending','under_review')) THEN RAISE EXCEPTION 'आपकी एक Subscription Payment Request पहले से Pending है। Admin approval का इंतज़ार करें।'; END IF;
 INSERT INTO public.subscription_payments(driver_id,subscription_id,plan_id,amount_inr,provider,status,metadata) VALUES(v_user,v_subscription,p_plan_id,v_plan.price_inr,'manual','pending',jsonb_build_object('source','driver_app','verification_required',true)) RETURNING id INTO v_payment;
 INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details) VALUES(v_user,v_subscription,'payment_requested',jsonb_build_object('payment_id',v_payment,'plan_id',p_plan_id,'amount_inr',v_plan.price_inr));
 RETURN v_payment;
END; $$;
REVOKE ALL ON FUNCTION public.driver_request_subscription(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_request_subscription(text) TO authenticated;

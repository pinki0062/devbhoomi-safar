-- Driver-only subscription safeguards. Customers and Hotel Owners are intentionally excluded.
-- Subscription payments/events are append-only; historical ride earnings and payment tables are untouched.
CREATE TABLE IF NOT EXISTS public.subscription_plans (
 id text PRIMARY KEY, name text NOT NULL, duration_days integer NOT NULL CHECK(duration_days>0),
 price_inr numeric(10,2) NOT NULL CHECK(price_inr>=0), active boolean NOT NULL DEFAULT true, updated_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO public.subscription_plans(id,name,duration_days,price_inr,active) VALUES
 ('daily','Daily',1,10,true),('weekly','Weekly',7,59,true),('monthly','Monthly',30,199,true)
ON CONFLICT(id) DO UPDATE SET name=excluded.name,duration_days=excluded.duration_days,price_inr=excluded.price_inr,active=excluded.active,updated_at=now();
CREATE TABLE IF NOT EXISTS public.driver_subscriptions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), driver_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE RESTRICT,
 trial_started_at timestamptz, trial_ends_at timestamptz, trial_used boolean NOT NULL DEFAULT false,
 plan_id text REFERENCES public.subscription_plans(id) ON DELETE RESTRICT,
 current_period_start timestamptz, current_period_end timestamptz,
 status text NOT NULL DEFAULT 'inactive' CHECK(status IN('inactive','trialing','active','expired','suspended','disputed')),
 exempt_by_admin boolean NOT NULL DEFAULT false, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
 CHECK((trial_started_at IS NULL AND trial_ends_at IS NULL) OR (trial_started_at IS NOT NULL AND trial_ends_at>trial_started_at))
);
CREATE TABLE IF NOT EXISTS public.subscription_payments (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), driver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
 subscription_id uuid REFERENCES public.driver_subscriptions(id) ON DELETE RESTRICT,
 plan_id text REFERENCES public.subscription_plans(id) ON DELETE RESTRICT, amount_inr numeric(10,2) NOT NULL CHECK(amount_inr>=0),
 provider text NOT NULL DEFAULT 'manual', provider_order_id text, provider_payment_id text,
 status text NOT NULL DEFAULT 'pending' CHECK(status IN('pending','paid','failed','refunded','disputed','under_review')),
 paid_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(), metadata jsonb NOT NULL DEFAULT '{}'::jsonb
);
CREATE TABLE IF NOT EXISTS public.subscription_events (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), driver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
 subscription_id uuid REFERENCES public.driver_subscriptions(id) ON DELETE RESTRICT,
 event_type text NOT NULL, details jsonb NOT NULL DEFAULT '{}'::jsonb, created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS public.subscription_payment_reviews (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), payment_id uuid NOT NULL REFERENCES public.subscription_payments(id) ON DELETE RESTRICT,
 opened_by uuid REFERENCES auth.users(id) ON DELETE SET NULL, assigned_to uuid REFERENCES auth.users(id) ON DELETE SET NULL,
 status text NOT NULL DEFAULT 'open' CHECK(status IN('open','investigating','resolved_paid','resolved_refund','rejected')),
 reason text NOT NULL, admin_notes text, resolution jsonb NOT NULL DEFAULT '{}'::jsonb,
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS subscription_payments_driver_created_idx ON public.subscription_payments(driver_id,created_at DESC);
CREATE INDEX IF NOT EXISTS subscription_reviews_status_idx ON public.subscription_payment_reviews(status,created_at DESC);
CREATE OR REPLACE FUNCTION public.prevent_subscription_history_delete() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$ BEGIN RAISE EXCEPTION 'Subscription payment and event history cannot be deleted'; END; $$;
REVOKE ALL ON FUNCTION public.prevent_subscription_history_delete() FROM PUBLIC,anon,authenticated;
DROP TRIGGER IF EXISTS subscription_payments_no_delete ON public.subscription_payments;
CREATE TRIGGER subscription_payments_no_delete BEFORE DELETE ON public.subscription_payments FOR EACH ROW EXECUTE FUNCTION public.prevent_subscription_history_delete();
DROP TRIGGER IF EXISTS subscription_events_no_delete ON public.subscription_events;
CREATE TRIGGER subscription_events_no_delete BEFORE DELETE ON public.subscription_events FOR EACH ROW EXECUTE FUNCTION public.prevent_subscription_history_delete();
ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.driver_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscription_payment_reviews ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON public.subscription_plans, public.driver_subscriptions, public.subscription_payments, public.subscription_events TO authenticated;
DROP POLICY IF EXISTS subscription_plans_read_active ON public.subscription_plans;
CREATE POLICY subscription_plans_read_active ON public.subscription_plans FOR SELECT TO authenticated USING(active);
DROP POLICY IF EXISTS driver_subscriptions_read_own ON public.driver_subscriptions;
CREATE POLICY driver_subscriptions_read_own ON public.driver_subscriptions FOR SELECT TO authenticated USING(driver_id=auth.uid() OR EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
DROP POLICY IF EXISTS subscription_payments_read_own ON public.subscription_payments;
CREATE POLICY subscription_payments_read_own ON public.subscription_payments FOR SELECT TO authenticated USING(driver_id=auth.uid() OR EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
DROP POLICY IF EXISTS subscription_events_read_own ON public.subscription_events;
CREATE POLICY subscription_events_read_own ON public.subscription_events FOR SELECT TO authenticated USING(driver_id=auth.uid() OR EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
DROP POLICY IF EXISTS subscription_reviews_admin_read ON public.subscription_payment_reviews;
CREATE POLICY subscription_reviews_admin_read ON public.subscription_payment_reviews FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
DROP POLICY IF EXISTS subscription_reviews_admin_insert ON public.subscription_payment_reviews;
CREATE POLICY subscription_reviews_admin_insert ON public.subscription_payment_reviews FOR INSERT TO authenticated WITH CHECK(EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
DROP POLICY IF EXISTS subscription_reviews_admin_update ON public.subscription_payment_reviews;
CREATE POLICY subscription_reviews_admin_update ON public.subscription_payment_reviews FOR UPDATE TO authenticated USING(EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator'))) WITH CHECK(EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN('owner','admin','operator')));
CREATE OR REPLACE FUNCTION public.admin_start_driver_subscription_trial(p_driver_id uuid) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_end timestamptz;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role IN('owner','admin')) THEN RAISE EXCEPTION 'Owner/Admin permission required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles WHERE user_id=p_driver_id AND verification_status='approved') THEN RAISE EXCEPTION 'Driver must be Admin-approved before trial activation'; END IF;
 INSERT INTO public.driver_subscriptions(driver_id,trial_started_at,trial_ends_at,trial_used,status)
 VALUES(p_driver_id,now(),now()+interval '30 days',true,'trialing') ON CONFLICT(driver_id) DO NOTHING;
 IF NOT FOUND THEN RAISE EXCEPTION 'This driver already has a subscription record; the one-time trial cannot be restarted'; END IF;
 v_end:=now()+interval '30 days';
 INSERT INTO public.subscription_events(driver_id,event_type,details) VALUES(p_driver_id,'trial_started',jsonb_build_object('duration_days',30,'starts_after_admin_approval',true));
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(auth.uid(),'driver_subscription_trial_started','driver',p_driver_id,jsonb_build_object('trial_days',30,'trial_ends_at',v_end));
 RETURN v_end;
END; $$;
REVOKE ALL ON FUNCTION public.admin_start_driver_subscription_trial(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_start_driver_subscription_trial(uuid) TO authenticated;
-- A new pending ride requires a valid subscription. Accepted/ongoing rides are not interrupted.
CREATE OR REPLACE FUNCTION public.driver_accept_taxi_booking(p_booking_id uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $function$
DECLARE v_driver_id uuid:=auth.uid(); v_category text; v_pickup text; v_pickup_locality text; v_pickup_district text; v_scheduled_at timestamptz; v_vehicle_id uuid; v_sub public.driver_subscriptions%ROWTYPE;
BEGIN
 IF v_driver_id IS NULL THEN RAISE EXCEPTION 'Login required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp WHERE dp.user_id=v_driver_id AND dp.verification_status='approved' AND dp.online=true AND cardinality(COALESCE(dp.service_areas,ARRAY[]::uuid[]))>0 AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR COALESCE(dp.service_areas,ARRAY[]::uuid[]) <@ dp.admin_service_areas)) THEN RAISE EXCEPTION 'Approved online driver with saved and authorized service areas is required'; END IF;
 SELECT b.vehicle_category,b.pickup,b.fare_snapshot->>'pickup_locality',b.fare_snapshot->>'district',b.scheduled_at INTO v_category,v_pickup,v_pickup_locality,v_pickup_district,v_scheduled_at FROM public.bookings b WHERE b.id=p_booking_id AND b.status='pending' AND b.driver_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking is no longer available'; END IF;
 IF v_scheduled_at<now()-interval '5 minutes' THEN RAISE EXCEPTION 'This ride has expired and can no longer be accepted'; END IF;
 SELECT * INTO v_sub FROM public.driver_subscriptions WHERE driver_id=v_driver_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Subscription record missing. Admin must activate the Driver trial or Driver must purchase a plan.'; END IF;
 IF v_sub.exempt_by_admin IS DISTINCT FROM true AND NOT(v_sub.status='trialing' AND v_sub.trial_ends_at>now()) AND NOT(v_sub.status='active' AND v_sub.current_period_end>now()) THEN RAISE EXCEPTION 'Subscription expired or inactive. Renew to accept new rides.'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.driver_profiles dp CROSS JOIN LATERAL unnest(COALESCE(dp.service_areas,ARRAY[]::uuid[])) assigned(area_id) JOIN public.service_areas sa ON sa.id=assigned.area_id AND sa.active=true WHERE dp.user_id=v_driver_id AND (cardinality(COALESCE(dp.admin_service_areas,ARRAY[]::uuid[]))=0 OR assigned.area_id=ANY(dp.admin_service_areas)) AND lower(COALESCE(v_pickup_locality,''))=lower(sa.locality) AND (NULLIF(v_pickup_district,'') IS NULL OR lower(v_pickup_district)=lower(sa.district))) THEN RAISE EXCEPTION 'यह बुकिंग आपके चुने हुए जिले और Service Area में नहीं है।'; END IF;
 SELECT v.id INTO v_vehicle_id FROM public.vehicles v WHERE v.driver_id=v_driver_id AND v.active=true AND v.verification_status='approved' AND (v_category IS NULL OR lower(v.category)=lower(v_category)) ORDER BY v.created_at ASC LIMIT 1;
 IF v_vehicle_id IS NULL THEN RAISE EXCEPTION 'No active approved vehicle matches this booking'; END IF;
 UPDATE public.bookings SET driver_id=v_driver_id,vehicle_id=v_vehicle_id,status='accepted' WHERE id=p_booking_id AND status='pending' AND driver_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Booking was accepted by another driver'; END IF;
 INSERT INTO public.booking_events(booking_id,actor_id,event_type,details) VALUES(p_booking_id,v_driver_id,'accepted',jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata) VALUES(v_driver_id,'taxi_booking_accepted','booking',p_booking_id,jsonb_build_object('vehicle_id',v_vehicle_id,'pickup_area_checked',true,'pickup_locality',v_pickup_locality,'pickup_district',v_pickup_district));
 RETURN true;
END; $function$;
REVOKE ALL ON FUNCTION public.driver_accept_taxi_booking(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.driver_accept_taxi_booking(uuid) TO authenticated;

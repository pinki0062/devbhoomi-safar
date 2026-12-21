-- 2026-12-21: align Admin action RPCs with canonical admin_accounts permissions.
-- Source-only migration. Do not apply to Production without separate approval.

CREATE OR REPLACE FUNCTION public.admin_save_tour_package(
  p_package_id uuid, p_title text, p_description text, p_adult_price numeric,
  p_child_price numeric, p_duration_days integer, p_itinerary jsonb,
  p_inclusions jsonb, p_exclusions jsonb
) RETURNS public.tour_packages
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_row public.tour_packages;
BEGIN
  IF auth.uid() IS NULL OR NOT (
    private.admin_has_permission('booking_management')
    OR private.admin_has_permission('tourism_management')
  ) THEN
    RAISE EXCEPTION 'Booking or tourism management permission required' USING errcode='42501';
  END IF;
  IF nullif(trim(p_title),'') IS NULL OR p_adult_price IS NULL OR p_adult_price < 0
     OR p_child_price IS NULL OR p_child_price < 0 OR p_duration_days IS NULL
     OR p_duration_days < 1 THEN
    RAISE EXCEPTION 'Valid title, non-negative adult/child prices and duration are required';
  END IF;
  IF jsonb_typeof(coalesce(p_itinerary,'[]'::jsonb)) <> 'array'
     OR jsonb_typeof(coalesce(p_inclusions,'[]'::jsonb)) <> 'array'
     OR jsonb_typeof(coalesce(p_exclusions,'[]'::jsonb)) <> 'array' THEN
    RAISE EXCEPTION 'Itinerary, inclusions and exclusions must be JSON arrays';
  END IF;
  IF p_package_id IS NULL THEN
    INSERT INTO public.tour_packages(title,description,adult_price,child_price,price,
      duration_days,itinerary,inclusions,exclusions,active,approval_status)
    VALUES(trim(p_title),p_description,p_adult_price,p_child_price,p_adult_price,
      p_duration_days,coalesce(p_itinerary,'[]'::jsonb),coalesce(p_inclusions,'[]'::jsonb),
      coalesce(p_exclusions,'[]'::jsonb),false,'pending')
    RETURNING * INTO v_row;
  ELSE
    UPDATE public.tour_packages SET title=trim(p_title),description=p_description,
      adult_price=p_adult_price,child_price=p_child_price,price=p_adult_price,
      duration_days=p_duration_days,itinerary=coalesce(p_itinerary,'[]'::jsonb),
      inclusions=coalesce(p_inclusions,'[]'::jsonb),exclusions=coalesce(p_exclusions,'[]'::jsonb),
      active=false,approval_status='pending'
    WHERE id=p_package_id RETURNING * INTO v_row;
    IF NOT FOUND THEN RAISE EXCEPTION 'Tour package not found'; END IF;
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'admin_save_tour_package','tour_package',v_row.id,
    jsonb_build_object('title',v_row.title,'approval_status','pending'));
  RETURN v_row;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_set_tour_package_status(
  p_package_id uuid, p_approval_status text, p_active boolean
) RETURNS public.tour_packages
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_row public.tour_packages;
BEGIN
  IF auth.uid() IS NULL OR NOT (
    private.admin_has_permission('booking_management')
    OR private.admin_has_permission('tourism_management')
  ) THEN
    RAISE EXCEPTION 'Booking or tourism management permission required' USING errcode='42501';
  END IF;
  IF p_approval_status NOT IN ('approved','rejected','pending') THEN
    RAISE EXCEPTION 'Invalid approval status';
  END IF;
  UPDATE public.tour_packages SET approval_status=p_approval_status,
    active=(coalesce(p_active,false) AND p_approval_status='approved')
  WHERE id=p_package_id RETURNING * INTO v_row;
  IF NOT FOUND THEN RAISE EXCEPTION 'Tour package not found'; END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'admin_set_tour_package_status','tour_package',v_row.id,
    jsonb_build_object('approval_status',v_row.approval_status,'active',v_row.active));
  RETURN v_row;
END; $$;

-- Driver subscription payment review and trial activation are Owner-only.
-- This replaces the legacy user_roles role test with the canonical active Owner
-- check used by Admin Panel access and other Owner-only administration RPCs.
CREATE OR REPLACE FUNCTION public.admin_review_driver_subscription_payment(
  p_payment_id uuid, p_decision text, p_admin_note text DEFAULT NULL
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','pg_temp' AS $$
DECLARE v_payment public.subscription_payments%ROWTYPE; v_plan public.subscription_plans%ROWTYPE; v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Active Owner permission required' USING errcode='42501';
  END IF;
  IF p_decision NOT IN('paid','failed') THEN RAISE EXCEPTION 'Decision must be paid or failed'; END IF;
  SELECT * INTO v_payment FROM public.subscription_payments WHERE id=p_payment_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Payment request not found'; END IF;
  IF v_payment.status NOT IN('pending','under_review') THEN RAISE EXCEPTION 'Payment request has already been reviewed'; END IF;
  IF p_decision='failed' THEN
    UPDATE public.subscription_payments SET status='failed',
      metadata=metadata||jsonb_build_object('admin_note',COALESCE(p_admin_note,''),'reviewed_by',auth.uid(),'reviewed_at',now())
    WHERE id=p_payment_id;
    INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details)
    VALUES(v_payment.driver_id,v_payment.subscription_id,'payment_rejected',
      jsonb_build_object('payment_id',p_payment_id,'admin_note',COALESCE(p_admin_note,'')));
    RETURN NULL;
  END IF;
  SELECT * INTO v_plan FROM public.subscription_plans WHERE id=v_payment.plan_id AND active=true;
  IF NOT FOUND THEN RAISE EXCEPTION 'Plan is no longer active'; END IF;
  UPDATE public.driver_subscriptions SET plan_id=v_plan.id,status='active',
    current_period_start=CASE WHEN current_period_end>now() THEN current_period_start ELSE now() END,
    current_period_end=GREATEST(COALESCE(current_period_end,now()),now())+(v_plan.duration_days||' days')::interval,
    updated_at=now()
  WHERE driver_id=v_payment.driver_id RETURNING current_period_end INTO v_end;
  UPDATE public.subscription_payments SET status='paid',paid_at=now(),
    metadata=metadata||jsonb_build_object('admin_note',COALESCE(p_admin_note,''),'reviewed_by',auth.uid(),'reviewed_at',now())
  WHERE id=p_payment_id;
  INSERT INTO public.subscription_events(driver_id,subscription_id,event_type,details)
  VALUES(v_payment.driver_id,v_payment.subscription_id,'subscription_activated',
    jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,'period_end',v_end));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_subscription_payment_approved','driver',v_payment.driver_id,
    jsonb_build_object('payment_id',p_payment_id,'plan_id',v_plan.id,'amount_inr',v_payment.amount_inr,'period_end',v_end));
  RETURN v_end;
END; $$;

CREATE OR REPLACE FUNCTION public.admin_start_driver_subscription_trial(
  p_driver_id uuid
) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,private,pg_temp AS $$
DECLARE v_end timestamptz;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN
    RAISE EXCEPTION 'Active Owner permission required' USING errcode='42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.driver_profiles
    WHERE user_id=p_driver_id AND verification_status='approved') THEN
    RAISE EXCEPTION 'Driver must be Admin-approved before trial activation';
  END IF;
  INSERT INTO public.driver_subscriptions(driver_id,trial_started_at,trial_ends_at,trial_used,status)
  VALUES(p_driver_id,now(),now()+interval '30 days',true,'trialing')
  ON CONFLICT(driver_id) DO NOTHING;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This driver already has a subscription record; the one-time trial cannot be restarted';
  END IF;
  v_end:=now()+interval '30 days';
  INSERT INTO public.subscription_events(driver_id,event_type,details)
  VALUES(p_driver_id,'trial_started',jsonb_build_object('duration_days',30,
    'starts_after_admin_approval',true));
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'driver_subscription_trial_started','driver',p_driver_id,
    jsonb_build_object('trial_days',30,'trial_ends_at',v_end));
  RETURN v_end;
END; $$;

REVOKE ALL ON FUNCTION public.admin_save_tour_package(uuid,text,text,numeric,numeric,integer,jsonb,jsonb,jsonb) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_set_tour_package_status(uuid,text,boolean) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.admin_start_driver_subscription_trial(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_save_tour_package(uuid,text,text,numeric,numeric,integer,jsonb,jsonb,jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_tour_package_status(uuid,text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_review_driver_subscription_payment(uuid,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_start_driver_subscription_trial(uuid) TO authenticated;


-- Allow either Booking or Tourism Operators to load the Admin tour-package list.
CREATE OR REPLACE FUNCTION public.admin_list_tour_packages()
RETURNS SETOF public.tour_packages
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, private, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT (
    private.admin_has_permission('booking_management')
    OR private.admin_has_permission('tourism_management')
  ) THEN
    RAISE EXCEPTION 'Booking or tourism management permission required' USING errcode='42501';
  END IF;
  RETURN QUERY SELECT * FROM public.tour_packages ORDER BY created_at DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_tour_packages() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_tour_packages() TO authenticated;

-- Keep tour-package image updates aligned with the same Booking OR Tourism
-- permission accepted by package create/update and approval actions.
CREATE OR REPLACE FUNCTION public.admin_set_tour_package_image(
  p_package_id uuid, p_image_path text
) RETURNS public.tour_packages
LANGUAGE plpgsql SECURITY DEFINER SET search_path='public','private','pg_temp' AS $$
DECLARE v_row public.tour_packages;
BEGIN
  IF auth.uid() IS NULL OR NOT (
    private.admin_has_permission('booking_management')
    OR private.admin_has_permission('tourism_management')
  ) THEN
    RAISE EXCEPTION 'Booking or tourism management permission required' USING errcode='42501';
  END IF;
  IF p_image_path IS NULL OR length(trim(p_image_path))=0 OR length(p_image_path)>500 THEN
    RAISE EXCEPTION 'Invalid tour package image path';
  END IF;
  IF split_part(p_image_path,'/',1) <> auth.uid()::text THEN
    RAISE EXCEPTION 'Image path must belong to the current admin';
  END IF;
  UPDATE public.tour_packages SET image_path=p_image_path
  WHERE id=p_package_id RETURNING * INTO v_row;
  IF NOT FOUND THEN RAISE EXCEPTION 'Tour package not found'; END IF;
  INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
  VALUES(auth.uid(),'tour_package_image_updated','tour_package',p_package_id,
    jsonb_build_object('image_path',p_image_path));
  RETURN v_row;
END; $$;

REVOKE ALL ON FUNCTION public.admin_set_tour_package_image(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_set_tour_package_image(uuid,text) TO authenticated;

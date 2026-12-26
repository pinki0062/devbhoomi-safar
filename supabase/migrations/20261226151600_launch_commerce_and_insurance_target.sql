-- Configurable proposed cover only. No claim of insurance, provider, fee or policy.
CREATE TABLE IF NOT EXISTS private.passenger_insurance_launch_configuration(
 id boolean PRIMARY KEY DEFAULT true CHECK(id),
 target_cover_inr numeric(12,0) NOT NULL CHECK(target_cover_inr BETWEEN 1 AND 100000000),
 updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE private.passenger_insurance_launch_configuration ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.passenger_insurance_launch_configuration FROM PUBLIC,anon,authenticated;
INSERT INTO private.passenger_insurance_launch_configuration(id,target_cover_inr) VALUES(true,500000) ON CONFLICT(id) DO NOTHING;
CREATE OR REPLACE FUNCTION private.get_launch_commerce_settings()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object(
 'subscriptions_enabled',EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true),
 'insurance_target_inr',(SELECT target_cover_inr FROM private.passenger_insurance_launch_configuration WHERE id=true),
 'insurance_provider_configured',false,'active_coverage',false,'premium_inr',NULL)
$$;
REVOKE ALL ON FUNCTION private.get_launch_commerce_settings() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.get_launch_commerce_settings() TO authenticated;
CREATE OR REPLACE FUNCTION public.get_launch_commerce_settings()
RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT private.get_launch_commerce_settings() $$;
REVOKE ALL ON FUNCTION public.get_launch_commerce_settings() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_launch_commerce_settings() TO authenticated;
CREATE OR REPLACE FUNCTION private.set_passenger_insurance_target(p_target_inr numeric)
RETURNS numeric LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE previous numeric;
BEGIN
 IF auth.uid() IS NULL OR NOT public.is_devboomi_owner() THEN RAISE EXCEPTION 'Owner permission required' USING ERRCODE='42501';END IF;
 IF p_target_inr IS NULL OR p_target_inr<>trunc(p_target_inr) OR p_target_inr NOT BETWEEN 1 AND 100000000 THEN RAISE EXCEPTION 'Valid proposed cover is required';END IF;
 SELECT target_cover_inr INTO previous FROM private.passenger_insurance_launch_configuration WHERE id=true FOR UPDATE;
 UPDATE private.passenger_insurance_launch_configuration SET target_cover_inr=p_target_inr,updated_at=now() WHERE id=true;
 INSERT INTO public.audit_logs(actor_id,action,target_type,target_id,metadata)
 VALUES(auth.uid(),'proposed_passenger_insurance_cover_updated','insurance_configuration',NULL,jsonb_build_object('previous',previous,'target',p_target_inr,'provider_confirmed',false));
 RETURN p_target_inr;
END $$;
REVOKE ALL ON FUNCTION private.set_passenger_insurance_target(numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.set_passenger_insurance_target(numeric) TO authenticated;
CREATE OR REPLACE FUNCTION public.set_passenger_insurance_target(p_target_inr numeric)
RETURNS numeric LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT private.set_passenger_insurance_target(p_target_inr) $$;
REVOKE ALL ON FUNCTION public.set_passenger_insurance_target(numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.set_passenger_insurance_target(numeric) TO authenticated;

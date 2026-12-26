-- Run with synthetic driver/customer/owner setup from parcel fixture. No actual payments or insurance.
DO $$BEGIN
 IF has_function_privilege('anon','public.get_launch_commerce_settings()','EXECUTE') OR has_function_privilege('anon','public.set_passenger_insurance_target(numeric)','EXECUTE') THEN RAISE EXCEPTION 'Anonymous commerce access';END IF;
END$$;
SET LOCAL ROLE authenticated;
DO $$DECLARE s jsonb;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000803',true);
 s:=public.get_launch_commerce_settings();
 IF s->>'subscriptions_enabled'<>'false' OR s->>'insurance_target_inr'<>'500000' OR s->>'active_coverage'<>'false' OR s->>'insurance_provider_configured'<>'false' OR s->>'premium_inr' IS NOT NULL THEN RAISE EXCEPTION 'Unsafe launch configuration';END IF;
 IF has_function_privilege('anon','public.set_passenger_insurance_target(numeric)','EXECUTE') THEN RAISE EXCEPTION 'Anonymous insurance config edit';END IF;
END$$;
RESET ROLE;
SET LOCAL ROLE authenticated;
DO $$DECLARE s jsonb;BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000803',true);
 BEGIN PERFORM public.set_passenger_insurance_target(600000);RAISE EXCEPTION 'Customer edited target';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000801',true);
 IF public.set_passenger_insurance_target(600000)<>600000 THEN RAISE EXCEPTION 'Owner target edit failed';END IF;
 s:=public.get_launch_commerce_settings();
 IF s->>'insurance_target_inr'<>'600000' OR s->>'active_coverage'<>'false' OR s->>'premium_inr' IS NOT NULL THEN RAISE EXCEPTION 'Target incorrectly became active coverage';END IF;
END$$;
RESET ROLE;
SELECT 'PASS: subscriptions OFF, authenticated proposed cover, owner-only audited editable target, no active policy or premium' AS launch_commerce_qa;

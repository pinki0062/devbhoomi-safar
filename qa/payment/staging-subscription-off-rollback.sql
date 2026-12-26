-- Run after isolated synthetic driver setup borrowed from parcel fixture.
-- Missing or disabled settings must reject all old subscription activation paths.
DO $$BEGIN IF EXISTS(SELECT 1 FROM public.partner_subscription_settings WHERE id=true AND enabled=true) THEN RAISE EXCEPTION 'Refused: launch subscription switch is ON';END IF;END$$;
SET LOCAL ROLE authenticated;
DO $$BEGIN
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000802',true);
 BEGIN PERFORM public.driver_request_subscription('fixture-plan');RAISE EXCEPTION 'legacy driver subscription bypass';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Partner subscription system is disabled' THEN RAISE;END IF;END;
 PERFORM set_config('request.jwt.claim.sub','00000000-0000-4000-8920-000000000801',true);
 BEGIN PERFORM public.admin_start_driver_subscription_trial('00000000-0000-4000-8920-000000000802');RAISE EXCEPTION 'legacy trial bypass';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Partner subscription system is disabled' THEN RAISE;END IF;END;
 BEGIN PERFORM public.admin_review_driver_subscription_payment('00000000-0000-4000-8924-000000000802','paid');RAISE EXCEPTION 'legacy paid bypass';EXCEPTION WHEN insufficient_privilege THEN IF SQLERRM<>'Partner subscription system is disabled' THEN RAISE;END IF;END;
END$$;
RESET ROLE;
DO $$BEGIN
 IF EXISTS(SELECT 1 FROM public.driver_subscriptions WHERE driver_id='00000000-0000-4000-8920-000000000802') OR EXISTS(SELECT 1 FROM public.subscription_payments WHERE driver_id='00000000-0000-4000-8920-000000000802') THEN RAISE EXCEPTION 'OFF guard created payment or subscription';END IF;
END$$;
SELECT 'PASS: missing/OFF global switch blocks legacy subscription requests, trials, paid approval; no new ledger rows' AS launch_finance_qa;

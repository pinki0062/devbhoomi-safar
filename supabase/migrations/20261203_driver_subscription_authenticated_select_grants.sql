-- Client SELECT is safe because RLS limits plans to active rows and all other reads to the owner/Admin.
GRANT SELECT ON public.subscription_plans, public.driver_subscriptions, public.subscription_payments, public.subscription_events TO authenticated;

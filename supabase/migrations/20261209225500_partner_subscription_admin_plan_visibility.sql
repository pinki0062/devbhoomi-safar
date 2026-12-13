-- v299: let authorized Admin roles inspect active and inactive plans; partners see active plans only.
DROP POLICY IF EXISTS partner_subscription_plans_read_active ON public.partner_subscription_plans;
CREATE POLICY partner_subscription_plans_read_active ON public.partner_subscription_plans
FOR SELECT TO authenticated USING (
  active OR EXISTS (SELECT 1 FROM public.user_roles ur WHERE ur.user_id=auth.uid() AND ur.role IN ('owner','admin'))
);
GRANT SELECT ON public.partner_subscription_plans TO authenticated;

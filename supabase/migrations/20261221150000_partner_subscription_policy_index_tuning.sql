-- Tune the newly added partner-subscription policies and remove the duplicate event index.
-- Authorization semantics are unchanged; auth.uid() is evaluated once per statement.

DROP POLICY IF EXISTS partner_subscriptions_read_self_admin ON public.partner_subscriptions;
CREATE POLICY partner_subscriptions_read_self_admin
ON public.partner_subscriptions FOR SELECT TO authenticated
USING (partner_user_id = (SELECT auth.uid()) OR public.is_devboomi_owner());

DROP POLICY IF EXISTS partner_subscription_events_read_self_admin ON public.partner_subscription_events;
CREATE POLICY partner_subscription_events_read_self_admin
ON public.partner_subscription_events FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.partner_subscriptions ps
    WHERE ps.id = subscription_id
      AND ps.partner_user_id = (SELECT auth.uid())
  )
  OR public.is_devboomi_owner()
);

DROP INDEX IF EXISTS public.partner_subscription_events_subscription_idx;

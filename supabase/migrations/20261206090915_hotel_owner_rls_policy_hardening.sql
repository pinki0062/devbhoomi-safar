-- Remove an overly broad duplicate owner UPDATE policy.
-- PostgreSQL combines permissive policies with OR; the duplicate policy
-- allowed hotel owners to bypass the stricter pending-only WITH CHECK.
-- Keep the owner policy that requires approval_status = 'pending' and the
-- separate Admin verification policy.
drop policy if exists "Devboomi owners update own hotel details" on public.hotels;

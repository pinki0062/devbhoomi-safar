-- v155: allow finance-only Operators to read financial ledger/account rows,
-- matching the permission checks in admin financial RPCs.
DROP POLICY IF EXISTS partner_financial_ledger_read_own ON public.partner_financial_ledger;
CREATE POLICY partner_financial_ledger_read_own ON public.partner_financial_ledger
FOR SELECT TO authenticated
USING (user_id = (SELECT auth.uid())
  OR private.admin_has_permission('security_deposit_manage')
  OR private.admin_has_permission('finance'));
DROP POLICY IF EXISTS partner_security_account_read_own ON public.partner_security_accounts;
CREATE POLICY partner_security_account_read_own ON public.partner_security_accounts
FOR SELECT TO authenticated
USING (user_id = (SELECT auth.uid())
  OR private.admin_has_permission('security_deposit_manage')
  OR private.admin_has_permission('finance'));

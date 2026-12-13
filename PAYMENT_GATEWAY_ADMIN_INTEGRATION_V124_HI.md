# Devbhoomi Safar — Payment Gateway Admin Integration v124

- Reused the existing v123 Admin Payment Gateway screen, state, and Supabase RPC helpers; no duplicate module was created.
- Finance-permission Operators can open the page in read-only mode and inspect settings/transactions. Only an active Admin Owner can edit settings.
- Removed the app-side online Security Deposit collection switch. The UI always keeps online collection OFF at this stage.
- Added a submit-time Owner check in the app as defense in depth. Database authorization remains authoritative.
- Added migration `20261130_payment_gateway_deposit_collection_lock_v124.sql` to reject attempts to enable online deposit collection and reset the current singleton setting to OFF / not-connected until verified server-side secrets and signed webhooks are implemented.
- Selecting a provider or Test/Live mode remains metadata only. No payment order, fake success, refund, or webhook was added.

## Apply / verify
1. Review and apply the v124 migration in Supabase SQL Editor.
2. Sign in as Admin Owner: verify settings can be viewed and saved, while connection remains `not_connected` and online collection remains OFF.
3. Sign in as an Operator with `finance`: verify read-only settings and transaction history; no edit controls should appear.
4. Sign in as an Operator without `finance`: Payment Gateway menu should remain hidden and direct RPC access should be denied by the database.
5. Test Expo/Android separately. This ZIP does not update Snack or an installed Android app automatically.

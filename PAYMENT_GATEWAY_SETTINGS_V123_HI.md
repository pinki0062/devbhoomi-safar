# v123 — Payment Gateway Settings Foundation (30 Nov 2026)

## What is prepared
- Admin menu: Payment Gateway Settings, with provider selection (None/Razorpay/Cashfree/Paytm/Other), Test/Live environment selection, merchant/public Key ID metadata, and a non-secret notes field.
- Separate online Security Deposit collection preferences for Driver, Hotel Owner, and Vehicle Owner.
- Connection state is deliberately limited to `not_connected` or `disabled` from the app. The UI cannot mark a provider Active/Configured.
- Payment transaction table supports pending, success, failed, cancelled, refund-pending and refunded records, including INR amounts, provider references, receipt reference and verification timestamp.
- Admin transaction history reads only the server-created transaction records.
- Only active Admin Owner can save gateway settings. Finance permission or Admin Owner can read settings and transaction history. Tables have RLS enabled and direct anon/authenticated table access revoked.
- Every settings save writes an Admin audit log.

## Safety / intentionally not connected
- No gateway provider has been connected. No credentials were supplied or stored.
- Secret keys, API secrets, webhook secrets and Supabase service-role keys must never be entered in the mobile app. Later, store provider secrets in Supabase Edge Function secrets or a properly configured server-side secret store, and let a verified webhook update payment status.
- The app cannot create or mark a payment successful. The transaction table is ready for trusted server/webhook insertion only; no fake transactions were inserted.
- Test/Live is a saved preference only; selecting Live does not mean live payments are enabled.
- Security Deposit collection preference does not change the existing manual Admin verification process or existing deposit gate. No deposits were collected or marked paid.
- No webhook, refund execution, payment receipt generation, booking checkout, or payout integration is included in this stage.

## Validation
- Supabase migration applied successfully.
- RLS verified enabled for `payment_gateway_settings` and `payment_transactions`.
- Direct SELECT privilege verified false for anon and authenticated on both tables.
- RPC execute verified: anon=false, authenticated=true; RPCs perform their own Admin Owner / Finance permission checks.
- `App.js` and `src/services/backend.js` passed TypeScript transpile syntax diagnostics (0 errors).
- Android/Expo runtime and actual gateway integration have not been end-to-end tested.

## Next
Choose a provider and complete KYC/merchant onboarding. Then configure server-side secrets and signed webhooks, test payment lifecycle in provider sandbox, and only after verified testing enable real payments.

# NaCaller Auth bridge — no-cost validation checklist

Status: preparation only. This checklist does not change application code, Supabase configuration, production data, or provider billing.

## Known repository constraints
- Mobile app uses `@supabase/supabase-js ^2.57.4`.
- Supabase client persists sessions through AsyncStorage with auto-refresh enabled.
- Current login still calls Supabase phone SMS OTP methods.
- Supabase Phone Provider is OFF in the owner-provided dashboard screenshot.
- NaCaller verification and Supabase Auth session issuance are separate operations.

## No-cost work allowed on this GitHub feature branch
1. Inspect the existing NaCaller Edge Function source and its database RPCs through the connected Supabase/GitHub tools; do not invoke provider start/voice endpoints.
2. Review request validation, phone normalization, request ownership, expiry, attempt limits, replay prevention, atomic consume, and response redaction.
3. Inspect the installed Supabase JS version's supported session APIs and confirm what credentials are required; do not create a production credential or user.
4. Add unit tests for pure validation/state-transition logic only, using fake provider responses and synthetic phone numbers.
5. Run repository-supported static checks/CI only when available; never trigger an APK/EAS build for this task.
6. Keep all changes on `feature/nacaller-auth-bridge`; do not merge or cherry-pick into main.

## Required test cases (mock only)
- malformed and non-Indian phone input rejected;
- request ID missing, unknown, expired, already consumed, or bound to another phone rejected;
- client-supplied `verified=true` is ignored;
- provider status must be checked server-to-server;
- voice fallback requires an explicit fallback request and is attempt-limited;
- two simultaneous consume attempts result in at most one success;
- provider timeout/error fails closed without issuing an Auth session;
- existing email-only Auth identities are never auto-linked or overwritten;
- NaCaller and Supabase secrets, OTPs, and session tokens never appear in logs or client bundles.

## Hard stop conditions
- Do not call NaCaller paid verification endpoints.
- Do not alter Supabase Auth provider settings, production users, production tables, or deployed Edge Functions.
- Do not change the current SMS login implementation.
- Do not change taxi ride, hotel check-in, or parcel OTP functions.
- Do not invent Supabase JWTs or use service-role credentials in the mobile app.
- Do not build an APK or merge this branch without explicit owner approval.

## Auth session gate
No implementation is safe to ship until a supported Supabase Auth path can exchange a successful NaCaller verification for a real user session without exposing a reusable password, fabricating a JWT, silently linking email identities, or allowing replay. If this cannot be demonstrated with mocks and documented APIs, report the blocker rather than bypassing it.

# NaCaller Authentication Architecture Decision (2026-12-17)

## Status
Architecture investigation only. No production login changes are authorized by this document.

## Current verified implementation
- The mobile app creates a Supabase client with AsyncStorage persistence, auto refresh, and persistent sessions.
- Existing login uses Supabase Phone Auth SMS OTP (signInWithOtp and verifyOtp).
- App/backend authorization calls rely on supabase.auth.getUser() / an authenticated Supabase Auth user.
- The deployed nacaller-phone-verification Edge Function is ACTIVE at Version 3. It starts and verifies NaCaller missed-call/voice checks and consumes a one-time verification record. It does not create a Supabase Auth session or issue a Supabase refresh token.
- NaCaller API key availability in Edge Function secrets and live phone verification have not yet been confirmed.

## Critical distinction
Supabase Third-Party Auth accepts JWTs from an external trusted issuer for Data API, Storage, and Realtime authorization. It is not the same as a Supabase Auth user session. Supabase's session model consists of a Supabase Auth access token and a rotating refresh token. A third-party JWT supplied through the Supabase client's accessToken callback does not, by itself, create that Auth session or guarantee that supabase.auth.getUser() returns a Supabase Auth user.

Official references:
- https://supabase.com/docs/guides/auth/third-party/custom-oidc
- https://supabase.com/docs/guides/auth/sessions
- https://supabase.com/docs/guides/auth

## Decision / safety gate
1. Keep the current Supabase SMS login as the active fallback. Do not remove or bypass it.
2. Do not treat a client-supplied verified: true flag as authentication.
3. Do not mint Supabase JWTs with an exposed legacy JWT secret or embed any service-role/signing secret in the app.
4. Do not assume that an OIDC issuer configured under Third-Party Auth will create a Supabase Auth session.
5. Before choosing an implementation, prove in a non-production test that the proposed identity flow supports:
   - verified phone identity bound to a stable UUID sub;
   - short-lived asymmetric-signed access JWT with kid and published JWKS;
   - authorization checks for existing RLS policies and auth.uid();
   - user lookup paths currently using supabase.auth.getUser();
   - safe mobile token persistence, expiry, refresh, logout, and revocation;
   - no privilege escalation into Admin/Driver/Hotel Owner roles.
6. If only Third-Party Auth is available, it will require a deliberate app/backend auth abstraction and a complete audit of all auth.getUser(), auth.uid(), RLS, Storage, Realtime, Edge Function, and role-check assumptions. Do not mix two identity systems casually.
7. Only after the above proof may the login UI be changed. Taxi ride OTP, Hotel check-in OTP, Parcel pickup OTP, and Parcel delivery OTP remain separate Devbhoomi Safar OTP workflows and must not be replaced by NaCaller.

## Required operator setup before live verification
- Store the NaCaller API key only in Supabase Edge Function secrets as NACALLER_API_KEY; never commit it or paste it into chat.
- Confirm the secret exists without revealing its value.
- Run NaCaller test-key flow first; test mode should not place real calls or consume credits.
- Then conduct two-device end-to-end tests before enabling production login.

## Current release gate
NOT READY for NaCaller-only login. SMS fallback remains enabled. No APK/E2E claim is made by this document.

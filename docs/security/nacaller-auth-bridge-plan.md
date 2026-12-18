# NaCaller → Supabase Auth bridge: implementation plan

Status: design checkpoint only. No production Auth settings, existing OTP functions, or customer login code are changed by this document.

## Current verified state
- App login currently calls `supabase.auth.signInWithOtp({ phone })` and `verifyOtp({ phone, token, type: 'sms' })`.
- Supabase Phone Provider is OFF in the dashboard screenshot supplied by the project owner.
- `nacaller-phone-verification` is ACTIVE v6 with `verify_jwt=false`. It supports missed-call start/status, voice start/check, and a consume action.
- The NaCaller function currently does not create a Supabase Auth session.
- Existing email Auth users must remain usable and must not be silently linked to phone identities.
- Taxi ride, hotel check-in, and parcel OTP flows are separate and out of scope.

## Required flow
1. App requests a NaCaller missed-call verification for a normalized Indian phone number.
2. App polls the server for status; if missed-call verification cannot complete, user may explicitly request voice fallback.
3. Server verifies the result directly with NaCaller; never trust a client-supplied `verified=true`.
4. Server atomically consumes the request once, checks expiry, phone match, method, attempts, and replay state.
5. Only then may a server-side Auth bridge establish a Supabase Auth identity/session.
6. App persists the returned Supabase session using the existing Supabase client storage; no service-role key or NaCaller API key is shipped in the app.

## Identity and account-linking rules
- Do not auto-link a verified phone to an existing email account.
- Do not overwrite email, password, phone, or metadata on existing users as a side effect of phone login.
- If a phone identity already exists, authenticate that exact phone identity.
- If it does not exist, create a phone-only Auth identity only after successful NaCaller verification.
- If Supabase Auth reports a uniqueness/conflict condition, stop and present a safe support path; do not merge identities automatically.
- Preserve current email login unchanged.

## Security requirements before implementation
- Keep NaCaller API key and Supabase service-role key server-only.
- Add server-side abuse controls for start, status polling, voice attempts, and exchange.
- Use opaque, short-lived, high-entropy exchange references; bind them to the verified phone and exact request ID.
- Enforce atomic single-use consumption and expiry in the database; never rely on a client-side flag.
- Do not expose a reusable permanent password or custom JWT to the client.
- Never log OTP codes, credentials, access tokens, refresh tokens, or provider secrets.
- Restrict CORS to known app/web origins where feasible; CORS is not an authentication mechanism.
- Review the unauthenticated function surface before enabling public production use.
- Add tests for replay, expired requests, wrong phone, mismatched provider phone, brute force, duplicate phone, network failure, and existing email account preservation.

## Supabase Auth bridge decision gate
Do not invent or hand-sign Supabase access/refresh tokens. Do not assume `auth.admin.generateLink` supports a phone OTP session exchange. Before coding, verify the currently supported Supabase Auth Admin API path for a phone-confirmed user and a client-consumable session.

**Documentation findings (18 Dec 2026):** Supabase's current passwordless Magic Link flow is documented for email only. Its documented phone sign-in alternatives are SMS OTP (which relies on a configured SMS provider) or phone + password. The docs do not describe a native phone OTP/session exchange that accepts a verification result from an external provider such as NaCaller. A phone+password bridge would require managing a password credential and does not meet the requirement to avoid giving the app a reusable password. References: [Passwordless email logins](https://supabase.com/docs/guides/auth/auth-email-passwordless) and [Password-based Auth](https://supabase.com/docs/guides/auth/passwords).

Candidate to validate only in an isolated Supabase test project/branch: server-side creation of a phone-confirmed Auth user with a cryptographically random one-time credential, followed by a tightly bound, one-time client sign-in exchange and immediate credential rotation/invalidating strategy. This remains a hypothesis, not an approved design. The documented phone+password method is not by itself an acceptable production solution. This is NOT approved for production until tests prove:
- the client receives only a short-lived one-time exchange capability (not a reusable account password);
- replay and race attempts fail;
- the created/located Auth user is the intended phone identity;
- session issuance works with the installed supabase-js version;
- existing email users and sessions remain unchanged.

If isolated testing cannot demonstrate a supported, race-safe exchange without exposing or rotating a reusable account password, stop. Next investigate an officially supported custom-auth/JWT integration only if NaCaller or a trusted backend can provide the required issuer/JWKS contract. Do not weaken Supabase Auth or hand-sign project JWTs.

## Rollout
- Implement and test only on this feature branch / isolated test environment.
- Keep SMS login code and Phone Provider settings untouched during development.
- Do not disable Twilio or enable production NaCaller billing without explicit owner approval.
- Do not alter taxi, hotel, or parcel OTP functions.
- After test evidence is reviewed, prepare a separate release plan. No APK build until the owner confirms all features are final.

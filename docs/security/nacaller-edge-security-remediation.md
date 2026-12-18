# NaCaller Edge Function Security Remediation

Status: isolated GitHub work branch; recovered source and partial hardening committed. No Production deployment or database changes.

Target: `supabase/functions/nacaller-phone-verification/index.ts`
Production source reviewed: deployed function v6, SHA-256 `b45df9b60b4b9e5f8bd1947dea873ba8553f59ac1a06bad0170830c1b9e71658`.
Branch: `fix/nacaller-edge-security-audit`

## Verified findings

1. The deployed v6 source existed in Supabase but was absent from GitHub `main/supabase/functions`. It has now been recovered into this branch as the baseline; the Production function remains unchanged.
2. `Access-Control-Allow-Origin: *` is returned for every request. CORS is not authentication; browser origins should be explicitly allowlisted. Native requests with no Origin header need an intentional policy.
3. Provider requests now use an 8-second timeout and a 16 KiB response cap; malformed/non-object JSON is rejected. These changes are committed on the isolated branch, not deployed.
4. Provider errors are now normalized for clients and raw error messages are no longer logged by the top-level handler. Verify every branch for sensitive logging before release.
5. Status requests now use POST JSON `requestId` or GET query parameter `requestId`, with a 1–200 character allowlisted identifier. Client compatibility has not yet been verified.
6. Consume now calls a new `nacaller_consume_verification` SECURITY DEFINER RPC. The migration locks the challenge row, checks phone, expiry, used state and method/status, and marks it consumed in one transaction. Pending missed-call challenges are accepted only after the Edge Function confirms the provider reports the same phone as verified. Migration is committed to this branch but NOT applied to Production; concurrency tests remain NOT RUN.
7. The current cleanup/retention policy for `nacaller_verifications` and `nacaller_start_limits` was not found in the reviewed function. Verify existing scheduled cleanup before adding one; avoid deleting active, unexpired challenges.
8. Both tables have RLS enabled and no policies. Current grants shown to `service_role` are limited to non-data privileges; service role is the intended server-only table access path. Keep service-role key out of client code.
9. `nacaller_allow_start` serializes starts by phone with an advisory transaction lock and enforces 3 starts per 15 minutes. `nacaller_record_voice_attempt` serializes per request and enforces 5 attempts. Preserve these protections and test concurrency.

## Required implementation sequence

- Recover the exact deployed v6 source into this branch, clearly marked as recovered baseline.
- Add bounded provider requests: explicit timeout, bounded response read, strict JSON/schema validation, and generic client-facing provider errors.
- Fix GET/POST status request contract and validate request ID format/length.
- Add origin allowlist configuration with explicit native/no-Origin behavior; do not mistake CORS for access control.
- Add an atomic consume RPC migration and tests for expiry boundary, phone mismatch, replay, and two concurrent consume attempts.
- Add safe log redaction and verify no secrets, OTP codes, or full phone numbers are logged.
- Review cleanup/retention and rate-limit table growth; add scheduled cleanup only after confirming available scheduler and retention requirements.
- Add mock-only tests for timeout, oversized/malformed provider body, 4th start request, 6th voice attempt, provider phone mismatch, expiry, replay, and concurrency.

## Client compatibility review\n\nThe checked-in Expo app `App.js` calls `requestOtp()` and `verifyOtp()` through `src/services/backend.js`, and those functions currently use Supabase SMS `signInWithOtp` / `verifyOtp`. No NaCaller client invocation or NaCaller UI flow was found in the checked-in `App.js` or `src/services/backend.js`. Therefore the recovered NaCaller endpoint contract is not currently wired into the checked-in app, and there is no app-side caller to validate against yet. Do not switch or replace the existing SMS login. Native requests without an `Origin` header are supported by the new CORS behavior; if a browser client is added, set `NACALLER_ALLOWED_ORIGINS` to its exact trusted origins before using it.\n\n## Release safety

- No Production SQL, Auth settings, secrets, Edge Function deployment, or provider calls in this branch.
- Do not enable/disable Supabase Phone Provider or alter existing SMS login.
- Do not alter Taxi Ride OTP, Hotel Check-in OTP, or Parcel OTP.
- No real NaCaller API calls and no real OTP generation during tests.
- Do not deploy until staging or an equivalent isolated test environment is available, tests pass, and the owner explicitly approves the exact deployment.

## Scope confirmed by owner

NaCaller optional-login evaluation is intended for both Customer and Hotel Owner panels. Existing Supabase SMS OTP remains enabled and unchanged as the fallback while a supported session-issuance design is validated.

## Additional Auth documentation finding

Supabase's current JavaScript admin.generateLink reference documents email-based signup, invite, magic-link, recovery, and email-change flows; it does not document a phone-based magic-link/session handoff for this use case. Supabase documents phone/password sign-in, but introducing a permanent password credential or temporary-password exchange would change the app's security model and is not approved as an implementation shortcut.

Therefore the current safe release gate remains: do not connect NaCaller verification directly to a service-role user creation call and do not claim login succeeded until a supported, tested Supabase Auth session exchange is identified. This is a technical blocker, not a request for NaCaller OIDC metadata.

## Follow-up handler review — additional blockers

A direct review of the current branch handler identified items that must be covered before runtime tests or release approval:

- The handler intentionally accepts requests with no Origin for native clients, while the deployed function has JWT verification disabled. Therefore the public start, voice, status, check, and consume actions remain directly callable by arbitrary clients. Per-phone start limiting and voice attempt limiting do not provide global/device/IP abuse controls.
- Incoming POST JSON now uses a streaming 8 KiB byte cap before parsing; malformed/non-object JSON is rejected and unsupported methods return 405. Helper tests cover oversized, malformed, primitive, and valid payloads. Full handler-level tests remain outstanding.
- Status polling and missed-call consume both make upstream status calls; they need abuse controls and request-level limits, not only a per-phone start counter.
- The current tests exercise helper functions and source-text contracts. They do not execute the actual request handler against mocked database/provider dependencies. Add handler-level tests before treating the Edge Function behavior as verified.
- CORS rejection is not a substitute for caller authentication, particularly for native requests and direct HTTP clients.

These are review findings only. No Production function, database, Auth setting, or secret was changed. The safe release gate remains closed until the handler has bounded input, meaningful abuse protection appropriate for a pre-authentication flow, handler-level mock tests, and a proven supported Supabase Auth session handoff for both Customer and Hotel Owner.


## Bounded client request bodies

The current branch now reads POST bodies through `readRequestJson` with an 8 KiB streaming cap, rejects oversized declared or streamed bodies with HTTP 413, rejects malformed/non-object JSON with HTTP 400, and rejects methods other than GET/POST with HTTP 405. These checks are committed to the isolated branch only. Helper tests cover the parser; they are not a substitute for executing the full request handler with mocked dependencies.


## Pre-authentication abuse-control design

A separate design note now documents the required layered controls before enabling the unauthenticated pre-authentication endpoint: server-verified human challenge, Android device-integrity evaluation, atomic per-action and global spend limits, polling minimization, redacted observability, retention, and a safe request sequence. This is design only; no challenge provider, secret, Play Integrity verifier, or Production control has been configured. See `docs/security/nacaller-preauth-abuse-control-design.md`.

The design deliberately does not treat CORS, a client installation ID, or a client-supplied IP header as authentication. It also preserves the requirement for a genuine Supabase access/refresh session before claiming NaCaller login is complete.

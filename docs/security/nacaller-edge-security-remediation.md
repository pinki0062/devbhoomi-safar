# NaCaller Edge Function Security Remediation

Status: isolated GitHub work branch; planning and recovery only. No Production deployment or database changes.

Target: `supabase/functions/nacaller-phone-verification/index.ts`
Production source reviewed: deployed function v6, SHA-256 `b45df9b60b4b9e5f8bd1947dea873ba8553f59ac1a06bad0170830c1b9e71658`.
Branch: `fix/nacaller-edge-security-audit`

## Verified findings

1. The deployed v6 source exists in Supabase but is absent from GitHub `main/supabase/functions`. The function must be recovered into version control before source changes can be safely reviewed.
2. `Access-Control-Allow-Origin: *` is returned for every request. CORS is not authentication; browser origins should be explicitly allowlisted. Native requests with no Origin header need an intentional policy.
3. Provider `fetch()` calls have no explicit AbortSignal timeout and the response body is read without a byte limit.
4. Provider error text is forwarded to clients and raw error messages are logged. Normalize client errors and avoid logging phone numbers, verification codes, provider payloads, credentials, or tokens.
5. Status request parsing mixes URL path tail and JSON body. POST should use a validated JSON `requestId`; GET should use one documented query/path contract.
6. Consume performs read/check followed by update. The final update has a used_at guard, but the verification status and expiry conditions are not all part of one atomic conditional operation. Move the complete decision into a narrowly scoped SECURITY DEFINER RPC that checks request ID, phone, verified state, unused state, and unexpired state in one transaction and returns success for exactly one row.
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

## Release safety

- No Production SQL, Auth settings, secrets, Edge Function deployment, or provider calls in this branch.
- Do not enable/disable Supabase Phone Provider or alter existing SMS login.
- Do not alter Taxi Ride OTP, Hotel Check-in OTP, or Parcel OTP.
- No real NaCaller API calls and no real OTP generation during tests.
- Do not deploy until staging or an equivalent isolated test environment is available, tests pass, and the owner explicitly approves the exact deployment.

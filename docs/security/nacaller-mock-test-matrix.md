# NaCaller Mock-Only Test Matrix

Date: 18 Dec 2026
Target: `feature/nacaller-auth-bridge`
Source under test: deployed `nacaller-phone-verification` v6, reviewed read-only.

## Test boundary

These are acceptance tests for a future isolated implementation. Use mocked NaCaller HTTP responses and a disposable local/test database only. Do not call the paid NaCaller API, do not use production credentials, and do not deploy. Existing production function is not modified by this document.

## Required behavior tests

| Area | Scenario | Expected result |
|---|---|---|
| Input | Missing phone, non-string phone, invalid Indian mobile | 400; no provider call; no challenge row |
| Input | Oversized JSON body / unsupported HTTP method | 413 or 400/405; no provider call |
| Start | Provider returns malformed JSON or missing request ID | 502; no challenge row treated as active |
| Start | Provider timeout, 5xx, 402 | Generic safe client error; no raw provider payload or secret in response/log |
| Start | Three allowed requests in 15 minutes | Allowed according to explicit policy |
| Start | Fourth request in 15 minutes | 429; provider not called |
| Start | Provider fails after limit reservation | Failure does not silently lock out a legitimate retry beyond the documented policy |
| Status | POST action=status with requestId in JSON body | Looks up exactly that request ID |
| Status | GET status route with malformed/missing ID | 400; never interpret function slug as request ID |
| Status | Unknown, expired, consumed request | 404/410; no provider status call where not appropriate |
| Status | Provider claims verified but phone differs | Remains unverified |
| Voice | Wrong code | 400; attempt count increments once |
| Voice | Sixth attempt | 429; provider check not called |
| Voice | Expired or already-used challenge | 410/409; provider check not called |
| Consume | Phone does not match challenge | 400; no state change |
| Consume | Challenge expired at exact boundary | Rejected |
| Consume | Challenge status is not verified | Rejected |
| Consume | Two concurrent consume calls | Exactly one succeeds; other receives conflict |
| Consume | Replayed consume request | 409; no second success |
| Security | Client submits `verified:true` without provider proof | Rejected; client flag is ignored |
| Security | Random/guessed request ID | No information leak; rejected |
| Security | Provider response contains HTML/large body | Bounded parse; safe generic error |
| Logging | Provider response includes code/token/phone | Secrets and codes never logged |
| Auth boundary | Challenge consumed | Still does not create an Auth session; caller must complete separate supported session exchange |

## Fix acceptance criteria before any production release

1. Use a single, explicit status request contract. POST must read a validated `requestId` from JSON; GET must parse a documented route shape. Never infer ID from the function's own base path.
2. Use a transaction or narrowly scoped SECURITY DEFINER RPC for consume. In the same atomic operation require matching phone, expected verified status, `used_at IS NULL`, and `expires_at > now()`; return success only for the one updated row.
3. Set explicit upstream timeout and response-size limits; validate JSON types and exact phone equality for both missed-call and voice verification.
4. Return stable, generic client-facing error codes. Keep raw provider errors and bodies out of client responses and logs.
5. Add abuse controls that do not rely on CORS: IP/device/provider limits, payload limits, request-ID validation, and a cleanup/retention policy.
6. Review database grants, RLS policies, constraints, and indexes independently. Service-role access stays server-only.
7. Confirm failed provider starts and rate-limit reservation semantics. Avoid both accidental lockout and unbounded provider spend.
8. Keep Auth session exchange separate. Do not return a reusable password or service-role credential to the app. Do not trust a client assertion of verification.

## Release gates

- Mock tests pass with concurrency and boundary-time cases.
- Static review confirms no changes to SMS Login, Taxi Ride OTP, Hotel Check-in OTP, or Parcel OTP.
- Separate supported Supabase Auth session exchange is proven with disposable test identities.
- Explicit owner approval is obtained before any production deploy, paid NaCaller call, Auth setting change, or Twilio removal.

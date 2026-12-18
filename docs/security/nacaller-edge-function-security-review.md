# NaCaller Edge Function Security Review

Date: 18 Dec 2026
Project: `azxlgjqxhncamdykdzjn`
Function: `nacaller-phone-verification`
Reviewed live version: 6
SHA-256: `b45df9b60b4b9e5f8bd1947dea873ba8553f59ac1a06bad0170830c1b9e71658`

## Scope and safety

Read-only review of the deployed Edge Function and the two referenced Postgres RPC definitions. No production code, database, secrets, Auth settings, provider settings, or OTP flows were changed. No paid NaCaller verification request was made.

## Existing protections confirmed

- NaCaller API key and Supabase service-role key are read from server environment variables, not embedded in the app source.
- Indian mobile numbers are normalized and validated server-side.
- `nacaller_allow_start` serializes per-phone starts with an advisory transaction lock and caps starts at 3 per 15 minutes.
- Voice attempts are serialized per request, require a pending, unexpired, unused voice request, and are capped at 5.
- Voice check compares the provider-verified phone with the stored phone.
- Consume checks the stored phone, expiry, and prior use, then performs a conditional update where `used_at IS NULL`, preventing two successful consumes of the same request.
- RLS is enabled on the verification storage tables; the function uses the service role only server-side.

## Issues to resolve before Login integration

1. **No Auth session exchange exists.** The function only proves phone verification and marks a challenge consumed. It does not establish a Supabase Auth session. Do not treat its `verified: true` response as a logged-in user or trust a client-supplied verification flag.
2. **Wildcard CORS.** `Access-Control-Allow-Origin: *` is broader than necessary. Restrict allowed origins to the app/web origins actually required, while remembering native clients do not rely on browser CORS as an authentication control.
3. **Start-limit reservation can be consumed by failed upstream calls.** The rate-limit row is inserted before the NaCaller API call. A provider outage or invalid upstream request can use one of the three slots. Decide whether this is intentional and consider recording successful starts separately without weakening abuse protection.
4. **Status route parsing is fragile.** In POST status mode, the code takes the last URL path segment before falling back to `body.requestId`. Calling the function base URL with `{action:"status", requestId:...}` will select the function slug as the ID. Define one unambiguous contract: request ID from a validated body field for POST, or from a documented path segment for GET.
5. **Consume should recheck all state in the atomic update.** The initial read checks expiry and used state, but the final conditional update only checks request ID, phone, and `used_at IS NULL`. Include unexpired and expected verified/pending-state conditions in a transaction/RPC so expiry/status cannot change between read and consume.
6. **Provider response and error handling needs hardening.** Bound upstream response size/time, validate response shape and phone consistently, avoid returning raw provider error text to clients, and ensure logs never include credentials, verification codes, or sensitive response bodies.
7. **Unauthenticated endpoint abuse controls need broader review.** `verify_jwt=false` is understandable for first-time verification, but add layered IP/device/provider limits, request ID entropy/format checks, payload size limits, and explicit method/action validation. Do not regard CORS as protection.
8. **Database policy/constraint inventory needs a clean follow-up.** RLS is enabled and the current read query returned the primary key plus rate-limit index, but the combined metadata query did not reliably surface policy/constraint rows. Verify table grants, policies, constraints, expiry indexes, and cleanup/retention before changing schema.

## Safe next implementation sequence

1. Add isolated unit/mock tests for the action contract, status parsing, provider failures, replay/race behavior, expiry boundary, and rate-limit behavior.
2. Fix and review the NaCaller challenge lifecycle on the feature branch only; do not deploy it to production yet.
3. Separately prove a supported Supabase Auth session exchange. Current function is not that exchange. Do not expose a reusable password, service-role key, or custom unsigned JWT to the mobile app.
4. Keep existing SMS login and Taxi, Hotel Check-in, and Parcel OTP flows unchanged until end-to-end phone login tests pass.
5. Require explicit owner approval before any production deploy, Auth provider change, paid NaCaller request, or removal of Twilio configuration.

## Current decision

**Not ready for Login integration or production deployment.** Continue with mock-only branch work and the separate Supabase Auth session-exchange investigation.

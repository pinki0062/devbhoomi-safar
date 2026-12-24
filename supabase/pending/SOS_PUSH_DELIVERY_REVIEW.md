# SOS push delivery — staging migration and hard-disabled worker verified

**Do not execute the SQL draft or staging receipt again. Do not deploy or schedule a worker, or apply a production migration, without separate approval.**
This is a disabled, Admin-only pilot for the existing customer and driver SOS
incidents. In-app SOS creation, recipient notifications, Safety Center, and the
112 dialer remain separate; push is not an emergency response guarantee.

## Staging validation and application — 2026-12-24

- Approved isolated branch `feature/sharing-trip-public-live-map` only. Staging project `skjrjqavyarvvqbuveyn` was healthy, PostgreSQL 17.12.
- Disposable real Auth/PostgREST CI passed: [run 51558769573](https://github.com/pinki0062/devbhoomi-safar/actions/runs/51558769573). The CLI-generated migration matched the source draft SHA-256 `77eafa444d5e980a4d8663e5c618b7b35f57ae333f31fb585345ffb6117808ce`.
- Exact SQL body first passed a rollback-only staging test. After explicit approval, applied only to staging as migration `20261224095839_sos_push_delivery` (159th staging migration; previous history retained).
- Exact applied query archived at `staging_applied/20261224095839_sos_push_delivery.sql`. This is a staging ledger receipt, intentionally kept out of automatic `supabase/migrations` until production migration ordering/history is reviewed and separately authorized. Do not run the draft or receipt again.
- Post-application staging rollback test passed: server-bound fake JWT sessions, Owner/Safety Operator eligibility, ordinary-account denial, anti-takeover, duplication prevention, current authorization revocation, session cascade, stale JWT denial, account switching. All synthetic fixture changes rolled back. Independent postcheck: migration present once, devices/SOS/queue/test users/test refresh tokens all 0, existing Admin count 1.
- Queue RLS enabled; clients have no table access and all three public invoker RPCs are executable only by service_role (not anon/authenticated). Security advisors have no new warnings/errors. The additional informational finding for queue RLS with no policies is intentional deny-by-default. Existing 197 SECURITY DEFINER callable warnings and leaked-password-protection warning predate this migration and need separate review.
- No worker Edge Function deployed, no active cron, no Firebase credentials or actual push, no APK, no production access or mutation. Next: separate approval for deploying disabled worker on staging; do not enable or schedule until remaining abuse-control review, FCM setup and controlled Android test.

## Staging Edge Function disabled deployment — 2026-12-24

- Deployed `sos-push-worker` version 1 on staging only, with gateway `verify_jwt: true`, using `index.staging-disabled.ts` and unchanged `worker.mjs`. Source commit `d75bf4db4f0211da0f2bafa552a6cacebe088322`.
- Entrypoint hardcodes `enabled: false`, supplies no service client or secrets, and rejects any attempted transport. The normal `index.ts` is not deployed. Environment settings alone cannot enable this version.
- Read back deployed source through Supabase and matched both files exactly. All three existing staging functions retained their versions, hashes, and JWT configurations.
- 30/30 Node tests passed; exact disabled entrypoint test passed with env access and network access forbidden.
- Actual deployed HTTP probes: missing JWT POST → 401 at gateway; valid staging legacy anon JWT POST with invalid fixture header/body → 503 `worker_disabled`; GET with the same JWT → 405 `method_not_allowed`. No keys printed or committed. Post-probe database counts: 0 queue rows, 0 device rows, 0 SOS rows, 0 active cron jobs, existing Admin count 1.
- No real Expo requests, FCM credentials, scheduled job, production deployment, APK or paid change. Next: separately review SOS abuse controls (trip status / actor request rate), then decide FCM and handset testing. Activation requires a separately authorized new deployment; do not enable by editing environment settings.

## Security and operation
- Derive incidents from the existing durable SOS table, not editable inbox rows.
- Send only to opted-in active Owner or Operator with the current `complaints`
  permission. The public worker API cannot select recipients or message content.
- Bind existing device rows to the authenticated server-side session; unbound
  rows are excluded. Successful server logout removes the bound registration.
- A second authorization check immediately precedes transmission. Push payload
  is intentionally generic: no SOS type, names, phone, vehicle, coordinates,
  booking IDs or incident IDs. There remains an inherent race between the
  final database check and provider acceptance, and a wholly offline logout
  that never reaches the server cannot be detected immediately.
- Chosen pilot defaults: a 5-minute send window, 60-second provider TTL,
  7-day device registration freshness, one distinct incident wake-up per device
  per minute, max three explicit send attempts,
  15-minute first receipt check, up to 24-hour receipt polling, 30-day
  terminal ledger retention. These are engineering defaults, not user-approved
  SLA or safety guarantees. Confirm them before enabling delivery.
- Record Expo tickets and receipts. Receipt OK means provider accepted,
  not handset display/read. A lost send response or expired send lease is
  unknown, not automatically retransmitted; this avoids duplicate pushes but
  may mean a notification is missed. In-app alert remains authoritative.
- Existing driver SOS RPC checks assigned trip/vehicle and idempotency, but it
  does not enforce the started-trip state or a per-actor frequency limit. Before
  enabling push, separately review server-side SOS abuse controls. The worker's
  per-device throttle reduces wake-up spam without dropping durable in-app incidents.
- Expired/invalid session, disabled Operator, resolved SOS, and unregistered
  token are guarded. DeviceNotRegistered cleanup is scoped by row, owner,
  session and token hash. Private delivery ledger is not client-readable.
- No Firebase credential, service-role key, Expo credential or worker secret
  belongs in the repository or a client. Worker defaults disabled, requires
  `DSAFAR_SOS_PUSH_ENABLED=true`, a private random
  `DSAFAR_SOS_PUSH_WORKER_SECRET` (at least 32 characters) and
  `EXPO_ACCESS_TOKEN`. Configure only in authorized staging server secrets.
  The worker accepts POST with its private header; do not expose the worker
  secret to apps or browsers. Keep the gateway's server authentication enabled
  when scheduling it. Do not send the worker secret in request URLs.

## Verification before release
1. `node --test tests/push-registration.test.mjs tests/sos-push-worker.test.mjs`
   executes pure mocked tests (no actual Expo or Supabase requests).
2. Use an empty disposable PostgreSQL cluster (not staging or production),
   create database `dsafar_push_test` and run
   `psql -X -v ON_ERROR_STOP=1 -d dsafar_push_test -f supabase/pending/sos_push_delivery_fixture.sql`.
   It loads the real original device-token migration and draft against a
   minimal schema. Run the additional isolated regression SQL and
   simultaneous worker claims using the `D-SAFAR SOS Push — Isolated PostgreSQL Validation`
   workflow. Run Supabase advisors and full integration with actual Auth separately.
3. After those tests, create the actual versioned migration with
   `supabase migration new sos_push_delivery`, review the generated file and
   security grants, and get separate approval before applying to staging.
   No timestamped migration is added here because the CLI/local PostgreSQL
   were unavailable. Confirm Auth session schema compatibility before release.
4. Only with separate approval, use the existing free staging project,
   approved EAS project and Android package to configure the correct Firebase
   FCM v1 credentials and Expo enhanced push security. Verify the app's
   device registration with a real Android development/testing build (not Expo
   Go), authorize a test worker invocation, and test controlled SOS fixtures
   including revoked users, offline logout and token rotation. Never dial 112
   or create a real emergency for automated testing.
5. Verify actual handset receipt and open the authenticated in-app Safety
   Center. Decide schedule/monitoring and free-tier impact before enabling
   recurring worker calls. Do not merge or deploy production without approval.

## Current evidence
Worker mocked tests and JS/TS syntax checks can run in the repository.
The SQL draft and SQL fixture require an actual PostgreSQL/Supabase runtime;
static review alone is not a database test. No recurring job, deployment,
database migration, FCM configuration, actual push or APK is part of this commit.

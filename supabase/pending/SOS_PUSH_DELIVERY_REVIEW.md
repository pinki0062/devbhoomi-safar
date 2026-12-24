# SOS push delivery — source review only

**Do not deploy, schedule or execute the SQL draft on staging/production.**
This is a disabled, Admin-only pilot for the existing customer and driver SOS
incidents. In-app SOS creation, recipient notifications, Safety Center, and the
112 dialer remain separate; push is not an emergency response guarantee.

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
   minimal schema. Run additional concurrent sessions to verify SKIP LOCKED,
   lease expiry, maximum attempts, exact-token cleanup after rotation,
   permission removal and late receipt handling; run Supabase advisors and
   a full Supabase local integration test with actual Auth.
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

# v383 Round Trip — Staging source and review

Base branch HEAD: `f32219b4172388314ad251f76e0c530da30e9621`. Scope: Personal and Sharing round trips only; preserve approved design, existing registration, OTP, SOS, payments and other bookings. No production migration, merge, paid provider, real push, or Play Store release.

## Database review
- Staging is `skjrjqavyarvvqbuveyn` (`devbhoomi-safar-staging`, ACTIVE_HEALTHY, ap-south-1). Production is `azxlgjqxhncamdykdzjn` and was not queried or modified. Project identification came from the project list.
- Candidate migration `supabase/migrations/20261226124400_sharing_round_trip_pairs.sql` uses additive private pair table, RLS, new limited-access functions and three scheduling guards. No DROP, TRUNCATE, DELETE, or removal of existing tables, policies or stored records; only new routines/table permissions are restricted. A guarded one-line qualification repairs an ambiguous `id` in the existing Staging server booking function without changing its other logic or grants.
- The ordinary runtime UPDATEs reserve an existing personal availability and save the server-verified both-way fare snapshot on the new booking; they do not delete historical rows. A rejected transaction rolls back both legs. The test fixture adds only disposable synthetic rows within a transaction ending in ROLLBACK, never a lasting auth account or storage object.
- Verified routes require unique real configured GPS polygons; no text-only or nearest-location bypass. Existing Staging has 91 active service areas, 0 configured polygons, 0 approved drivers, and 0 approved active vehicles. Real provider availability and real authenticated phone/network delivery are not verified. A genuine road-route E2E cannot be certified until authoritative boundaries and compliant test partner data exist. No invented live polygons or bypass.

## Actual Staging rollback results
- Initial candidate hit an existing Personal booking SQL error: ambiguous `id` in `create_taxi_booking_with_quote_server`. Corrected only that exact line and reran.
- Executed updated migration + `qa/round-trip/staging-rollback.sql` on actual isolated Staging PostgreSQL inside BEGIN/ROLLBACK. PASS: service-only ACL, polygon verification, impossible return rejection, atomic Sharing pair, independent return seats, failed return rollback, cross-mode overlap, Personal both-way fare and exclusive vehicle reservation.
- Executed candidate migration plus prior `supabase/pending/staging_booking_replacement_fixture.sql` in a separate Staging rollback transaction. PASS: prior replacement, Taxi OTP, Hotel booking/OTP, Parcel and SOS fixture.
- Confirmed original test transaction rolled back (no table, no fixture users, no boundary changes). Fixture tests execute real SQL on Staging, but use synthetic accounts, approved-document metadata and provider distance values inside a rollback; they are not real provider, phone, concurrency-load or hardware tests.

## Release boundary
- Source-level and public emulator probes are not proof of actual insured passengers, real OTP, road routing, push, or a public release. Keep the candidate labeled Staging-only. No final APK before the actual gate passes.
- Local regression suite after fixes: **158/158 passed**; Expo public config and JS/JSX/TS syntax passed; Maestro static check: 100 mapped IDs, 44 executable UI probes, 56 blocked, no acceptance certification. Source/app versionCode 383 is for Staging only. Public UI probe enhancements for return fields are not yet run on an emulator.

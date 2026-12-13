# Devbhoomi Safar — v90

Driver matching safety update. Open ride discovery and ride acceptance both reject stale pending rides (older than five minutes past scheduled time). Approved driver, online status, active assigned locality, matching approved vehicle, atomic assignment, booking event and audit checks are preserved.

Apply migration `supabase/migrations/20261130190000_driver_open_ride_expiry_guard_v90.sql` to a matching Supabase project. The live Supabase project used for this work has already received this migration.

No production driver or booking test data was fabricated. End-to-end testing requires a real approved driver, approved vehicle, service-area assignment, terrain and fare configuration.

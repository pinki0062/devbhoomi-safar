# Driver Open Ride Expiry Guard — v90

- Driver open-ride listing now hides pending bookings scheduled more than five minutes in the past.
- Driver acceptance repeats the expiry check inside the locked booking transaction, preventing stale rides from being accepted through a direct RPC call.
- Existing checks remain: approved + online driver, assigned active service area, matching approved active vehicle, one-driver-only assignment, booking event, and audit log.
- Supabase migration: `20261130190000_driver_open_ride_expiry_guard_v90.sql`.
- No test bookings or driver records were created. The live project currently has no production booking/driver records available for end-to-end ride testing.
- Expo client continues using the existing RPCs; no client API change is required for this server-side guard.

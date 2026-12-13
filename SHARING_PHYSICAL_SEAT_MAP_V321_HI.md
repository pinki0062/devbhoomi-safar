# Devbhoomi Safar v321 — Sharing Seat Booking Security Fix

- v320 physical-seat layout migration reviewed against the connected Supabase schema and current Sharing booking lifecycle.
- Live project baseline at review: 0 Sharing trips, 0 Sharing bookings, 0 vehicles; therefore no legacy trip-seat inventory backfill was needed.
- Fixed the migration timestamp to 9 Dec 2026, after the live v314 migration sequence.
- Removed client EXECUTE permission from legacy count-only `book_sharing_seats`; customer booking must use `book_sharing_seat_numbers` so physical seats cannot be bypassed. The seat-number SECURITY DEFINER function invokes the internal count helper.
- Added PostgREST schema reload notification after the changed RPC return signature.
- Existing driver approval, vehicle approval, 2-hour advance booking, Home Pickup, ₹100 advance, fare cutoff, seat surcharge and audit/notification logic are preserved.

## Verification boundary

This is a source and migration candidate. It is not evidence of a live migration, two-customer concurrency test, Android device test, Realtime test, Google Maps test, OTP test, GPS test or APK build. Do not mark Green Signal until those tests pass.

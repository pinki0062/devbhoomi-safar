# Devbhoomi Safar v85 — Taxi Matching & Sharing Safety

## Supabase migration applied
`taxi_sharing_approval_and_self_booking_guards_v85`

- Both `create_sharing_trip` RPC overloads now require the selected vehicle to be both Active and Admin-approved.
- `book_sharing_seats` now prevents a driver from booking seats on their own published trip.
- The existing atomic seat decrement, available-seat condition, scheduled status, two-hour lead-time rule, audit log, and transaction behavior are preserved.
- No booking, trip, driver, or vehicle records were created or modified during testing.

## Live verification
- Both Sharing Trip creation overloads contain the approved-vehicle guard.
- Seat booking RPC contains the own-trip booking block.
- Current `shared_taxi_trips` record count at audit time: 0.
- Driver booking accept RPC still locks the pending booking row and only assigns an approved, active vehicle matching category and pickup service area.
- Open ride list still filters by vehicle category and assigned active service area.
- The app source now checks that the selected Sharing Trip vehicle is Active + Approved and that the driver profile is Approved + Online before calling Supabase.

## Limitations
- End-to-end live ride test requires at least one real approved driver, approved vehicle, customer account, configured service-area terrain, and active fare rules. No fabricated records were inserted.

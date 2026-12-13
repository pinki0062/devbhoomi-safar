# Devbhoomi Safar v86 — Customer Taxi Booking Readiness

## Expo app change
- Customer Taxi submit now validates the scheduled time before requesting a fare.
- The app obtains the server-side fare quote before creating the booking.
- If fare quote fails (for example, pickup locality has no Hilly/Plain setup or no active fare rule exists), the app stops and explains that the Admin must configure the pickup area's terrain and vehicle fare rule.
- It no longer displays a misleading “booking request sent” message when fare configuration prevents the booking from being created.
- Existing route distance, fare snapshot, location coordinates/place IDs, booking history and cancellation flow are preserved.

## Supabase audit (no schema change required)
- Existing `create_taxi_booking_with_quote` overloads enforce login, valid booking type, non-empty pickup/drop, valid distance, future/current schedule, active service area with terrain, Auto service eligibility, server-side fare quote, and booking event insertion.
- Existing `quote_taxi_fare` selects an active fare rule and computes base, per-km, waiting, night, toll, parking and permit charges.
- Existing customer cancellation RPC locks the booking row and permits customer cancellation only while pending and before a driver is assigned.
- Existing driver status RPC locks the booking and enforces accepted → driver_arriving → ongoing → completed.
- Existing customer driver-location RPC only exposes location for the customer's own active booking.
- Existing RLS limits customers to their own booking records; Admin booking visibility is permission-checked.

## Live configuration blockers found
At the time of this audit:
- Taxi bookings: 0
- Booking events: 0
- Active fare rules: 0
- Active service areas: 91
- Previous readiness audit found all 91 active service areas missing Hilly/Plain terrain classification.

Therefore live taxi fare quote and booking cannot succeed until the Admin sets terrain for pickup localities and creates active fare rules for vehicle categories and area types. No fake bookings or pricing were inserted.

## Validation
- App.js and backend.js TypeScript transpilation diagnostics: 0.
- Existing Supabase RPCs and RLS were inspected; no redundant database migration was applied.

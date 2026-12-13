# Devbhoomi Safar v82 — Taxi Booking Schedule Validation

## Paired changes
- Expo source: `createTaxiBooking()` now validates the requested schedule before calling Supabase.
- Supabase: both overloads of `create_taxi_booking_with_quote` now reject schedule times more than five minutes in the past.
- The five-minute tolerance allows immediate bookings despite normal mobile/network latency.
- The SQL verification confirms both overloads contain the server-side guard.

## Preserved rules
- Existing fare calculation, area classification, Auto service-area check, route coordinates, Place IDs, fare snapshot, booking events and audit log behavior remain unchanged.
- No fares or service-area settings were invented.
- The current project still needs Admin to configure active fare rules and Hilly/Plain area classifications before real fare quotes can work in production.

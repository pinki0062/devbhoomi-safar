# Devbhoomi Safar v266 – Nearest Driver Quote Integration

- Outstation Personal fare preview now calls `customer_quote_nearest_driver_taxi_fare` with the selected Pickup GPS, vehicle category, and route distance.
- Preview displays nearest driver's pickup distance, selected terrain, per-km vehicle rate, route distance, and total fare.
- Booking creation remains server-side. The booking SQL function now reselects the nearest fresh approved/online driver and snapshots that driver's vehicle rate and fare atomically into the booking.
- Local Taxi fare path is unchanged.
- Existing Google Maps route verification and map implementation are retained.

## Validation
- `node --check App.js` passed.
- `node --check src/services/backend.js` passed.
- Supabase migrations for quote/assignment were applied successfully.
- Real device GPS, driver availability, customer fare acceptance, and end-to-end booking have not yet been tested. Do not treat this source as a verified production APK.

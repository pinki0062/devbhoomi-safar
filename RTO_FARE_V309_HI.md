# Devbhoomi Safar v309 — RTO Fare Unification

- Admin selects vehicle RTO fare class and AC/Non-AC during pending vehicle review. Luxury and Super Luxury are Non-AC / not-applicable.
- Personal outstation nearest-driver quote now reads Admin-managed `fare_rules` using the vehicle's Admin-approved RTO class; it no longer reads driver-entered per-km values.
- Sharing trip publication now calculates whole-vehicle fare from the Admin hilly RTO rate and Google route distance; existing departure cutoff and confirmed-seat fare lock remain in place.
- Auto/Bike/Scooter remain Local-only; Admin fare defaults are seeded in prior migrations.
- Live Supabase migrations through v309 applied successfully.

## Not yet release-verified
- Android device end-to-end tests (OTP, Maps/GPS, booking, driver live presence, Sharing cutoff).
- Full server-side enforcement for every possible Local/Personal booking path and complete GST/Surge/Time policy. v308 defaults remain time charge ₹0, surge 1.0x, GST 0%.
- Legacy function overload cleanup beyond the exact active Sharing function used by this app.

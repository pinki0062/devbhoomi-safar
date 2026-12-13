# Devbhoomi Safar v310 — Admin RTO Fare Integration Status

## Source changes carried forward
- Admin-managed RTO class and AC/Non-AC classification on vehicle approval.
- Admin-managed `fare_rules` are the source for per-km rates.
- Local Auto (plain only) and Bike/Scooty (local-only) initial rates remain in the fare rules.
- Personal nearest-driver fare quote selects the nearest approved online vehicle, reads its Admin-approved RTO class, and uses the Admin fare rule for the pickup terrain.
- Sharing trip publication calculates whole-vehicle route fare from Google route distance and the Admin hilly fare rule; seat price is initialized from whole-vehicle fare / published seats. Existing departure cutoff workflow remains in place.
- Legacy `create_sharing_trip` overloads accepting a caller-supplied fare have EXECUTE revoked for authenticated and anon roles; the distance + Admin-rate overload remains executable for authenticated users.

## Live database status
Migrations v305–v309 were applied to the configured Supabase project. Live SQL inspection confirmed the fare rules and Admin vehicle classification columns. The v309 SQL definition was inspected after application.

## Important limitations / not release-certified
- The live fare calculator currently uses neutral defaults for time charge (0), surge (1.0x), and GST (0%). The trip duration is passed through from the app but does not yet add a time charge. Admin still edits the per-km/base/minimum values through Fare Management.
- This package has not been built into an APK. OTP, Google Maps/GPS, end-to-end booking, driver matching, sharing cutoff and Android device tests remain unverified.
- A live DB migration is not the same as verifying the mobile app against the live backend. Test with an approved Admin, approved vehicle with RTO classification, and approved online drivers before enabling bookings.

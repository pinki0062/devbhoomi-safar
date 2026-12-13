# Devbhoomi Safar v95

Driver Taxi Rides screen update: Open Taxi Rides, Active Taxi Rides and Sharing Trips now refresh automatically every 15 seconds while an authenticated driver is Online and on the Rides screen. The app shows the last successful refresh time. Polling stops when leaving the screen, going Offline, switching role, or signing out. Manual refresh remains available.

Supabase audit: driver open-ride discovery and acceptance RPCs remain SECURITY DEFINER with authenticated-only execute; anonymous execute is false. Existing server checks remain authoritative. No DB migration was needed for this client polling enhancement.

Validation: App.js and src/services/backend.js TypeScript transpile diagnostics: 0. ZIP integrity verified.

Live end-to-end testing with two real devices remains pending; live Supabase currently has no taxi bookings, driver profiles or vehicles.

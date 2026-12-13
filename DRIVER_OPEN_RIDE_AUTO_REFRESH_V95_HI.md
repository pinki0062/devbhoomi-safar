# Driver Open Ride Auto Refresh — v95

- Driver Rides screen automatically refreshes Open Taxi Rides, Active Taxi Rides and Sharing Trips every 15 seconds while the driver is authenticated, Online, and viewing the Rides screen.
- The screen displays the last successful refresh time.
- Polling stops when the driver leaves the Rides screen, goes Offline, changes role, or signs out.
- A request lock prevents overlapping refresh calls.
- Supabase remains authoritative: `driver_list_open_taxi_bookings()` continues to enforce approved/online status, assigned service area, matching vehicle and expiry rules. No new database migration was required.
- Manual Refresh remains available.
- Live two-device booking test still requires a real approved driver profile/vehicle and a customer booking. Current Supabase has zero taxi bookings, driver profiles and vehicles; do not use fake records for sign-off.

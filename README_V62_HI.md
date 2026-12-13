# Devbhoomi Safar v62 – Customer Auto-Refresh Live Tracking

## Changes in v62
- Customer Taxi Booking History can start/stop live tracking for an assigned active ride.
- While the history screen is open and tracking is enabled, the app fetches the driver's latest permitted location every 10 seconds.
- Shows freshness, last update time, coordinates, and GPS accuracy when available.
- Provides an Open in Maps action for the latest coordinate.
- Tracking polling stops when the user stops tracking or leaves the history screen.

## Important limitations
- This is polling-based refresh, not a continuously animated in-app map.
- Driver location publishing still requires the Driver to start foreground location sharing and grant location permission.
- Background location tracking is not included; it needs additional Android permissions, background-task implementation, and device testing.
- Google Maps route/ETA and API-backed map rendering are not configured in this release.
- Validate with real Customer and Driver accounts before production use.

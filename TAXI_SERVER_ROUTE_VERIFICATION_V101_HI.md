# v101 — Server-side Taxi Route Verification

## Supabase Edge Function
- Updated `google-maps-proxy` to version 2; JWT verification remains enabled.
- Existing autocomplete, place details and route actions are preserved.
- Added `create_taxi_booking`: Google Routes is called again on the server; client-provided distance is ignored.
- The function calls the existing booking RPC using the caller's Bearer JWT and incoming publishable API key. It does not use or expose a service-role key.
- The server-computed distance is stored with source `google_routes_server_verified`; route-resolved endpoint coordinates are saved when Google returns them.
- If Google Routes or the server key is unavailable, booking fails closed instead of trusting client distance.

## Expo
- Customer taxi booking invokes the Edge Function booking action instead of calling the database booking RPC directly.
- UI requires a successful Google Routes preview, and the server recomputes the route at booking time.
- Route provider naming is aligned to `google_routes`.
- Existing Supabase fare RPC calculates and snapshots the fare from the verified distance.

## Validation and remaining test
- App.js and backend.js TypeScript transpile diagnostics: 0.
- Live Edge Function: version 2, ACTIVE, JWT verification enabled.
- A real Google Routes request could not be run here. `GOOGLE_MAPS_API_KEY`, Google Routes API enablement and billing must be configured; otherwise the function returns an error and does not create a booking.
- Real Customer/Driver mobile E2E test remains pending.

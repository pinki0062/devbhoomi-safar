# Devbhoomi Safar v218 — Taxi Map & Road Route Renderer

## Source-backed implementation
- Expo SDK 56's official `bundledNativeModules.json` lists `react-native-maps` `1.27.2` as the SDK-matched version.
- The `react-native-maps` v1.27.2 upstream package declares React Native `>=0.76.0` and React `>=18.3.1`; this project uses React Native 0.85.3 and React 19.2.3.
- The upstream v1.27.2 API supports Android MapView, Marker, and Polyline.
- `App.js` now imports `MapView`, `Marker`, `Polyline`, and `PROVIDER_GOOGLE` and draws the normalized road geometry returned by the existing Google Routes / OpenRouteService Edge Function.
- Pickup, each resolved Stop, and Drop are rendered as markers when their coordinates are valid.
- The camera region is calculated from route bounds. Route changes clear the previous route snapshot, then refresh distance, geometry, markers, and map region together.
- Route polyline is not synthesized: it is rendered only when the routing provider returns at least two valid geometry points.
- Stop ordering and the two-stop limit remain unchanged.

## Existing project integration reused
- `src/services/maps.js` decodes Google encoded polylines and converts ORS GeoJSON `[longitude, latitude]` points into `{ latitude, longitude }`.
- `supabase/functions/google-maps-proxy/index.ts` already calculates driving routes and returns `routeGeometry`, `originPoint`, `destinationPoint`, and resolved Stops.
- The Edge Function coordinate validator now rejects empty strings, preventing a blank coordinate from being interpreted as `(0,0)`; Google route endpoint markers now use valid supplied coordinates or the route leg endpoints.
- Stop autocomplete uses Google Places when configured and falls back to the device geocoder; selected fallback coordinates are carried into the route request.
- The customer taxi form exposes Scooter, Bike, Car, Auto, and Taxi choices; the old free-text vehicle field remains hidden.
- The pre-booking server fare estimate and keyboard focus scroll behavior remain in the active root `App.js`.

## Required Android map credential (not included in source)
- Native Google Maps display requires a separate Android-restricted Maps SDK key. The existing Supabase `GOOGLE_MAPS_API_KEY` is server-side for Places/Routes and must not be copied into the APK.
- Enable **Maps SDK for Android** in the same or a dedicated Google Cloud project.
- Create a separate API key restricted to **Maps SDK for Android**, package `com.devbhoomisafar.app`, and the EAS Android signing SHA-1 fingerprint.
- Google Maps Platform billing must be active for the Android Maps SDK. The key must be stored as the EAS environment secret `GOOGLE_MAPS_ANDROID_API_KEY`; `app.config.js` injects it into `android.config.googleMaps.apiKey` at build time.
- `eas.json` now explicitly maps the preview APK profile to EAS `preview` environment and production AAB profile to EAS `production` environment.
- No API key is committed to this ZIP or source code.

## v218 source audit result
- Customer Local / Personal / Outstation screens now have selectable vehicle category buttons; vehicle remains mandatory before booking.
- Stop Search: Google Places autocomplete with device geocoder fallback; chosen Stop coordinates and place identifiers flow into route requests.
- Fare Preview: the existing server `quote_taxi_fare_for_pickup` RPC is called before submission; submission requests a fresh server quote again.
- Keyboard: focused text fields scroll the main form into view; the Stops fields use the same behavior.
- Route snapshot is cleared immediately when Pickup, Drop, Stop text, Stop selection, or Stop order changes, preventing an old route line/fare from appearing as current.
- Android app versionCode is now 218. Existing package ID and EAS project ID are preserved.

## Validation limits
- Static source/config checks are possible here. A full npm install, native Android compile, map tile load, and physical-device route test require network access, the restricted Android Maps key, and an EAS/native build.
- Do not claim the map is device-tested until those checks pass.

## Production readiness dependencies carried forward from prior audits
- Earlier platform audit records show 0 active taxi fare rules, 0 approved drivers, and 0 active vehicles; 0 of 71 hill areas had tested driving windows in that audit. These counts must be rechecked live before public launch. If no active fare rule exists for the selected pickup area/vehicle, the fare preview correctly reports unavailable and booking is blocked by the server.
- The prior Supabase audit could not verify the presence of `GOOGLE_MAPS_API_KEY` or `ORS_API_KEY` without exposing secret values. Their current live configuration remains unverified.
- The Edge Function source correction in this ZIP has not been deployed to Supabase from this workspace; the currently deployed function remains the last previously verified version until a deployment is explicitly performed and rechecked.

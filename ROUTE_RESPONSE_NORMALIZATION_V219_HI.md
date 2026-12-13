# Devbhoomi Safar v219 — Route response normalization fix

## v218 source review finding
The current Supabase `google-maps-proxy` v14 route response returns:
- `geometry`: array of `{ latitude, longitude }` points
- `origin` and `destination`: coordinate objects
- `stops`: resolved stop coordinate objects for the route/booking response where applicable

The v218 mobile service previously expected `routeGeometry`, `originPoint`, and `destinationPoint`, and only normalized wrapped geometry objects. This meant a valid route could return a distance while the map polyline and endpoint markers remained empty.

## Changes in v219
- `src/services/maps.js` now accepts the v14 `geometry` array as well as the older wrapped geometry formats.
- Maps `origin`/`destination` into the app's `originPoint`/`destinationPoint` names.
- Preserves resolved `stops`, falling back to the selected stop inputs when route response omits them.
- Android `versionCode` advanced to 219.
- Existing project identifiers and dependencies are unchanged.

## Checks
- `node --check src/services/maps.js` — PASS.
- JSON parse of `app.json` — PASS during edit.
- This is a source-level correction only. No npm install, Expo prebuild, native Android compile, EAS build, device test, or Supabase deployment was performed.

## Still open
- Google-native map currently remains in App.js. OSM/Leaflet WebView migration is not implemented in this version.
- ORS secret presence and actual route service availability are not verified.
- Public OSM tile service usage policy must be respected; for commercial scale, choose a provider with suitable terms/SLA or self-host.

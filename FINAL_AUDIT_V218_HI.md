# Devbhoomi Safar v218 — Final Source Audit

तारीख: 05 दिसंबर 2026
आधार: मौजूदा v217 source ZIP से निकाली गई v218 working copy; पुराने taxi/maps audit documents; Expo SDK 56 official source; react-native-maps v1.27.2 upstream source.

## लागू source changes
- Customer Local / Personal / Outstation taxi में Scooter, Bike, Car, Auto, Taxi picker.
- Stop search: Google Places autocomplete; API unavailable होने पर Android device geocoder fallback.
- Selected Pickup / Drop / Stop coordinates route request में भेजे जाते हैं.
- अधिकतम 2 Stops UI और Edge Function में enforce.
- Booking से पहले server-side fare preview; booking submit पर final server quote फिर से.
- Text field focus पर form auto-scroll.
- Android native Google Map: Pickup, Stops, Drop markers और route service से मिली road geometry पर Polyline.
- Route input बदलने पर पुराना route snapshot तुरंत clear होता है.
- Empty coordinates को `(0,0)` मानने वाली Edge Function source bug सुधारी गई.
- Android `versionCode` 218; existing package ID और EAS project ID सुरक्षित.

## Dependency evidence
- Expo SDK 56 official `bundledNativeModules.json`: `react-native-maps` `1.27.2`.
- Upstream v1.27.2 package compatibility: React >=18.3.1, React Native >=0.76.0; current project React 19.2.3 / React Native 0.85.3.
- Lockfile package version and integrity sourced from Expo SDK 56 `pnpm-lock.yaml`; `@types/geojson` dependency also pinned.

## Static validation results
- `App.js`: TypeScript JSX parser — PASS.
- Supabase Edge Function `index.ts`: TypeScript parser — PASS.
- `src/services/maps.js`: `node --check` — PASS.
- `app.config.js`: `node --check` — PASS.
- `package.json`, `package-lock.json`, `app.json`, `eas.json`: JSON parse — PASS.
- Dynamic config without key and with test-only environment variable — PASS; no test key written to source.
- Structural checks: map package, polyline, markers, Stop autocomplete/fallback, fare preview, keyboard auto-scroll, max-two-stop guard, coordinate validation — PASS.

## Not yet verified / external requirements
- npm registry DNS lookup currently fails (`Could not resolve host: registry.npmjs.org`). Therefore full `npm ci`, Expo prebuild, native Android compilation, EAS APK build, and physical Android map test were NOT run.
- Google Maps Android display requires Maps SDK for Android enabled, active Google Maps Platform billing, and a separate Android-restricted API key. Set EAS secret `GOOGLE_MAPS_ANDROID_API_KEY` in the `preview` and `production` EAS environments. Restrict it to package `com.devbhoomisafar.app` and the EAS Android signing SHA-1. The Supabase server key must not be placed in the APK.
- Supabase `GOOGLE_MAPS_API_KEY` and `ORS_API_KEY` current secret presence cannot be verified from this source audit. Stop fallback can use device geocoder, but road routing still needs a working Google Routes key or ORS key.
- Prior v149 audit recorded zero active taxi fare rules, zero approved drivers, zero active vehicles, and no tested hill-driving windows for 71 hill areas. Recheck live data; the fare preview correctly fails when no matching active fare rule exists.
- The Edge Function source correction in this ZIP has not been deployed to Supabase. Deploy and verify separately before relying on the coordinate fix in production.

## Release decision
Source integration and static checks: PASS.
Native install/build/device verification: PENDING.
Do not label this version production-ready until the Android key is configured, dependencies install, native build succeeds, and the route is tested on a physical Android device.
No APK was built in this audit.

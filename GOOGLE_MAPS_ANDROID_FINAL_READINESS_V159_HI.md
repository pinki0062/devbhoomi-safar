# Devbhoomi Safar – Google Maps, Supabase Edge Function और Android Final Readiness v159

तारीख: 01 दिसंबर 2026
आधार: v158 ZIP source inspection + live Supabase function metadata, SQL, security advisors और recent logs.

## Google Maps Edge Function
- `google-maps-proxy` Supabase project में ACTIVE है, version 4, `verify_jwt=true`.
- Deployed source और ZIP source समान code flow दिखाते हैं: Places autocomplete/details, Routes API, authenticated taxi booking; Google key Edge Function env से पढ़ी जाती है, Expo client में नहीं.
- Booking action user bearer token से `auth.getUser()` validate करती है, फिर service-role RPC `create_taxi_booking_with_quote_server` call करती है.
- RPC anon/authenticated EXECUTE दोनों false; function body केवल `auth.jwt()->>'role' = 'service_role'` स्वीकार करती है. This is intentional service-only boundary.
- `GOOGLE_MAPS_API_KEY` और `SUPABASE_SERVICE_ROLE_KEY` के actual secret values/status को available Supabase tools से inspect नहीं किया जा सकता. Secret values कभी output/report में नहीं मांगे/दिखाए. Function deployment active होने से secret configured होने का प्रमाण नहीं मिलता.
- Last 24h edge logs में `google-maps-proxy` invocation evidence नहीं मिला; इसलिए कोई live Places/Routes request नहीं चलायी (user ने testing बाद में करने को कहा है).
- CORS currently wildcard `*`; JWT verification is enabled. Consider restricting origins when production domains are fixed.
- `getDrivingRoute()` sends GPS coordinate fields, but Edge Function currently builds Google route waypoints from place ID or address and ignores those coordinate fields. Selected place IDs are not passed by current getDrivingRoute call; address routing remains the current behavior.

## Customer / Driver / Hotel integration
- Source review in v158 indicates customer taxi route + server booking, transactional multi-room hotel booking, approved tour package booking, parcel/complaint connections.
- Driver online/open ride/accept flows use approval, active vehicle, service area and row-lock checks; ride status progression is constrained.
- Hotel Owner inventory and booking actions are owner-scoped/transactional; document and media buckets private.
- No authenticated device E2E or test bookings/users were run, per user's instruction.

## Android build readiness
- Android package: `com.devboomisafar.app`.
- `eas.json`: preview internal APK and production AAB profiles present.
- `app.json`: `extra.eas.projectId` absent; cannot start EAS cloud build without linking the user's EAS project. Do not invent a project ID.
- No `package-lock.json`, yarn.lock or pnpm-lock in archive. Attempted `npm install --package-lock-only --ignore-scripts --no-audit --no-fund`, timed out; no lockfile was generated.
- No APK was built.

## Validation
- `node --check` passed for backend.js, supabase.js, index.js.
- app.json/eas.json/package.json JSON parse passed.
- ZIP integrity passed.
- No live database data, users, bookings, payments, or secrets were changed/read.

## Remaining blockers
1. Verify/set required Supabase Edge Function secrets securely in Supabase Dashboard (do not paste keys into chat).
2. Confirm Google Cloud Places API (New) and Routes API enabled, billing and server-key restrictions set.
3. Link Expo project via EAS and add the actual `extra.eas.projectId`.
4. Generate and commit package lockfile in a network-enabled build environment; then build preview APK.
5. Run full device E2E only after user says app is complete and authorizes testing.

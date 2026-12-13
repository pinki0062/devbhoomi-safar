# Devbhoomi Safar – Android Dependency & EAS Readiness v162

तारीख: 01 दिसंबर 2026

## v161 archive और source review
- v161 ZIP integrity: passed.
- Google Maps route Edge Function में pickup/drop latitude-longitude validation (finite numeric values और valid geographic ranges) मौजूद है.
- Coordinates न होने पर selected Place ID, और उसके अभाव में address fallback है.
- `src/services/maps.js` route call में pickup/drop coordinate fields भेजता है.
- Customer taxi screen से current pickup GPS coordinates form state में रखे जाते हैं और route request में भेजे जाते हैं.
- Google Maps route response में `distanceKm`, `distanceText`, `durationText`, `provider` लौटते हैं. Screen अभी `startAddress/endAddress` भी दिखाने की कोशिश करता है, लेकिन Edge Function route response में ये fields नहीं लौटते; UI में ये address labels खाली रह सकते हैं. यह display-only inconsistency है, route distance calculation का blocker नहीं.

## Android / Expo configuration
- Expo slug: `devbhoomi-safar`.
- Android package: `com.devbhoomisafar.app`.
- `eas.json` में preview internal APK profile और production AAB profile मौजूद.
- `app.json` में `extra.eas.projectId` अभी absent है; किसी account/project id का अनुमान नहीं लगाया.
- उपलब्ध connected tool catalog में Expo/EAS account/project/build actions नहीं मिले; इसलिए account project discovery या EAS build इस environment से नहीं किया जा सका.

## Dependency lockfile attempt
- Runtime: Node v22.16.0, npm 10.9.2.
- `npm install --package-lock-only --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=60000` चलाया.
- Command 300 सेकंड tool limit में timeout हुआ.
- कोई package-lock.json या node_modules उत्पन्न नहीं हुआ. कोई नकली/अधूरी lockfile नहीं बनाई.
- इसलिए reproducible install और cloud APK build अभी blocked हैं.

## Static checks
- `node --check` passed: `src/services/backend.js`, `src/services/supabase.js`, `index.js`.
- JSON parse passed: `package.json`, `app.json`, `eas.json`.
- No user E2E tests, booking, payment, database writes, Edge Function deployment, or secret changes were performed.

## Remaining blockers
1. Expo account के मौजूदा EAS project की exact project ID account-linked access से प्राप्त करना.
2. Network-enabled npm dependency resolution से lockfile generate करना.
3. `GOOGLE_MAPS_API_KEY` और `SUPABASE_SERVICE_ROLE_KEY` की presence Supabase Dashboard में secure तरीके से confirm करना; secret values chat में साझा न हों.
4. Edge Function v161 code deploy करना और उसके बाद user-requested completion stage पर Android preview APK build करना.

## Status
v162 is a verification/report archive only. It does not claim an APK build or live deployment.

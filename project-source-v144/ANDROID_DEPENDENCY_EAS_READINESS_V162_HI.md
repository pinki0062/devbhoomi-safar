# Devbhoomi Safar – Android Dependency & EAS Readiness v162

तारीख: 01 दिसंबर 2026

## v161 source review
- v161 ZIP integrity passed.
- Google Maps route Edge Function validates finite pickup/drop coordinates and geographic ranges; fallback order is Place ID then address.
- src/services/maps.js sends pickup/drop coordinate fields; current pickup GPS is stored in form state and passed to route request.
- Route response omits startAddress/endAddress although screen attempts to display them; display-only inconsistency.

## Expo / Android
- slug devbhoomi-safar; package com.devbhoomisafar.app.
- eas.json contains preview internal APK and production AAB profiles.
- app.json lacks extra.eas.projectId. No project ID guessed.
- Available connected tools expose no Expo/EAS project or build actions, so account discovery/build could not be done here.

## Dependency attempt
- Node v22.16.0, npm 10.9.2.
- npm install --package-lock-only --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=60000 timed out at 300 seconds.
- No package-lock.json or node_modules generated; no incomplete lockfile kept.

## Static checks
- node --check passed: src/services/backend.js, src/services/supabase.js, index.js.
- JSON parse passed: package.json, app.json, eas.json.
- No E2E tests, bookings, payments, DB writes, Edge Function deploys, or secret changes performed.

## Remaining blockers
1. Obtain exact existing EAS project ID via account-linked Expo access.
2. Generate lockfile in a network-enabled npm environment.
3. Securely confirm Google Maps and Supabase service-role secrets in Supabase Dashboard; never share secret values in chat.
4. Deploy reviewed Edge Function and build Android preview APK after dependencies/EAS link are ready.

v162 is a report/archive only; no APK build or live deployment is claimed.
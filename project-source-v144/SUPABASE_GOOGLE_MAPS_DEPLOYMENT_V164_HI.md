# Devbhoomi Safar – EAS / Lockfile / Google Maps Deployment Report v164

तारीख: 01 दिसंबर 2026

## Google Maps Edge Function – deployed and verified
- Supabase project azxlgjqxhncamdykdzjn ACTIVE_HEALTHY.
- google-maps-proxy was ACTIVE v4 with verify_jwt=true.
- Deployed update: ACTIVE v5, verify_jwt=true. Post-deploy list/get confirmed active version 5.
- SHA-256: ab5d88190c502ee18bce96575fd9f85b6dcbfef0c37015fecdf8dcf1a4a29b22.
- New code consumes validated pickup/drop latitude/longitude for Google Routes; fallback is Place ID then address.
- Booking branch validates signed-in user with auth.getUser() and uses server-side SUPABASE_SERVICE_ROLE_KEY to call create_taxi_booking_with_quote_server.
- No Google API request or booking test was run.

## Secrets
Available Supabase tools do not expose a secrets status/list endpoint. GOOGLE_MAPS_API_KEY and SUPABASE_SERVICE_ROLE_KEY values were not accessed or changed. Deployment does not prove GOOGLE_MAPS_API_KEY exists; if missing, runtime returns 503. Verify configured secret names securely in Supabase Dashboard; do not paste values into chat.

## Lockfile
Attempted npm install --package-lock-only --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=90000. Dependency resolution exceeded the 300-second execution limit. No lockfile was created; no fabricated lockfile added.

## EAS project ID
Searched app.json, eas.json and v163 archive; no extra.eas.projectId/projectId. No Expo/EAS connector or account CLI session is available in this session. ID cannot be inferred safely from slug/package ID; no guessed ID or new project was created. APK build not started.

## Final
Google Maps deployment complete (v5, JWT on, active verified). Lockfile and existing EAS project ID remain blocked by registry timeout and unavailable Expo account/project access. No DB data/schema, secrets, bookings, payments or users changed.
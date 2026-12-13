# Devbhoomi Safar – EAS / Lockfile / Google Maps Deployment Report v164

तारीख: 01 दिसंबर 2026

## 1) Google Maps Edge Function – DEPLOYED AND VERIFIED
- Supabase project: `azxlgjqxhncamdykdzjn` (ACTIVE_HEALTHY).
- Function: `google-maps-proxy`.
- Before deployment: ACTIVE version 4, `verify_jwt=true`.
- Deployed update: ACTIVE version 5, `verify_jwt=true`.
- Post-deploy list/get verification confirmed version 5 and active status.
- SHA-256 reported by Supabase: `ab5d88190c502ee18bce96575fd9f85b6dcbfef0c37015fecdf8dcf1a4a29b22`.
- Deployed code now consumes validated pickup/drop latitude/longitude for Google Routes; fallback order is Google Place ID then address.
- Taxi booking branch validates signed-in user via `auth.getUser()` and invokes `create_taxi_booking_with_quote_server` using server-side `SUPABASE_SERVICE_ROLE_KEY`.
- `verify_jwt` remained enabled. No service-role key or Google API key is included in mobile source.
- No live Google API request, test booking, or user E2E test was run.

## 2) Secret status – NOT VERIFIABLE WITH AVAILABLE ACCESS
- Function source reads `GOOGLE_MAPS_API_KEY`, `SUPABASE_URL`, and `SUPABASE_SERVICE_ROLE_KEY` from Edge Function environment.
- Available Supabase tools do not expose a secrets-list/status endpoint. Secret values were not requested, displayed, or changed.
- Deployment success does not prove `GOOGLE_MAPS_API_KEY` is configured. If absent, function returns HTTP 503 at runtime. This remains a secure dashboard-side verification item.

## 3) npm lockfile – STILL BLOCKED
- Root package.json was inspected; Expo / React Native dependencies are pinned/ranged as currently authored.
- Attempted: `npm install --package-lock-only --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=90000`.
- npm dependency resolution did not finish within the 300-second execution limit. No package-lock.json was produced.
- No hand-written or fabricated lockfile was added.

## 4) Existing Expo EAS project ID – NOT RECOVERABLE FROM AVAILABLE SOURCES
- Checked app.json, eas.json and the full v163 archive for `extra.eas.projectId` / `projectId`; none is present.
- No Expo/EAS connector or account/CLI session is exposed in this ChatGPT tool session.
- Exact EAS project ID cannot be safely inferred from app slug/package ID. `app.json` was not populated with a guessed ID; no new EAS project was created.
- EAS APK build was not started.

## Final status
- Google Maps function deployment: COMPLETE (version 5, JWT verification on, active verified).
- Lockfile: BLOCKED by dependency registry/resolution timeout.
- Existing Expo EAS project ID: BLOCKED by unavailable Expo account/project access.
- No DB schema/data changes, no secrets changes, no booking/payment changes, and no user testing.

# Devbhoomi Safar – Google Maps Coordinate Route Fix v161

- Updated `supabase/functions/google-maps-proxy/index.ts` to use valid pickup/drop lat/lng via Routes API `location.latLng`.
- Fallback order: Place ID, then typed address.
- Existing `src/services/maps.js` already sends these coordinate fields.
- Local source archive only; live Edge Function not redeployed, no DB writes, no secrets accessed, no test booking/API request.
- Node syntax checks passed for maps.js/backend.js/supabase.js/index.js; app/package/eas JSON parsed successfully.
- Deno CLI unavailable, so Edge Function TypeScript compile not run.
- APK remains blocked pending exact EAS project ID/link, reproducible npm lockfile, and build-capable Expo/EAS environment.

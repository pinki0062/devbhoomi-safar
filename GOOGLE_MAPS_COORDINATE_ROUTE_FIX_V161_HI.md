# Devbhoomi Safar – Google Maps Coordinate Route Fix v161

तारीख: 01 दिसंबर 2026

## v160 के बाद किया गया source सुधार
- `supabase/functions/google-maps-proxy/index.ts` के route waypoint resolver को सुधारा.
- अब pickup/drop के valid latitude/longitude उपलब्ध हों तो Google Routes API को `location.latLng` भेजे जाते हैं.
- Coordinates missing/invalid होने पर fallback क्रम Google Place ID, फिर typed address है.
- Latitude/longitude की numeric validity और geographic bounds validate होते हैं.
- `src/services/maps.js` पहले से coordinate fields भेज रहा था; अब Edge Function उन्हें consume करती है.

## सुरक्षा / दायरा
- केवल local project source archive बदला गया.
- Live Supabase Edge Function redeploy नहीं किया गया.
- कोई DB migration/write, secret read/change, user test, booking test या Google API request नहीं किया गया.

## Validation
- `src/services/maps.js`, `src/services/backend.js`, `src/services/supabase.js`, `index.js`: Node syntax checks passed.
- `package.json`, `app.json`, `eas.json`: JSON parse passed.
- Edge Function TypeScript runtime compilation अभी execute नहीं हुई क्योंकि इस environment में Deno CLI उपलब्ध नहीं है.
- Expo EAS project linking और APK build अभी blocked हैं: exact `extra.eas.projectId` उपलब्ध नहीं, npm lockfile generation network timeout के कारण अधूरा, और direct Expo/EAS connector/CLI उपलब्ध नहीं.

## अगला चरण
Expo project के exact EAS ID/account linking को verify करना, dependency lockfile network-enabled environment में बनाना, Edge Function deployment review/approval, फिर preview APK build.

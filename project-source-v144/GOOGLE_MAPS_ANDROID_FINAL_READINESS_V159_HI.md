# Devbhoomi Safar – Google Maps, Supabase Edge Function और Android Final Readiness v159

तारीख: 01 दिसंबर 2026
आधार: v158 ZIP source inspection + live Supabase function metadata, SQL, security advisors और recent logs.

## Google Maps Edge Function
- google-maps-proxy Supabase project में ACTIVE है, version 4, verify_jwt=true.
- Deployed source और ZIP source समान code flow दिखाते हैं: Places autocomplete/details, Routes API, authenticated taxi booking; Google key Edge Function env से पढ़ी जाती है, Expo client में नहीं.
- Booking action user bearer token से auth.getUser() validate करती है, फिर service-role RPC create_taxi_booking_with_quote_server call करती है.
- RPC anon/authenticated EXECUTE दोनों false; function body केवल service_role स्वीकार करती है.
- GOOGLE_MAPS_API_KEY और SUPABASE_SERVICE_ROLE_KEY के actual secret values/status को available tools से inspect नहीं किया जा सकता. Secret values कभी output/report में नहीं मांगे/दिखाए.
- Last 24h edge logs में google-maps-proxy invocation evidence नहीं मिला; कोई live Places/Routes request नहीं चलाई.
- CORS wildcard *; JWT verification enabled. Production domains तय होने पर CORS origins सीमित करें.
- getDrivingRoute GPS coordinate fields भेजता है, लेकिन Edge Function इन्हें ignore करके place ID/address से route बनाता है. Current getDrivingRoute call selected place IDs भी pass नहीं करता; address-based route behavior ही लागू है.

## Customer / Driver / Hotel integration
- Customer taxi route + server booking, transactional multi-room hotel booking, approved tour package booking, parcel/complaint connections source में मौजूद.
- Driver online/open ride/accept flows approval, active vehicle, service area और row-lock checks उपयोग करते हैं; ride status progression constrained है.
- Hotel Owner inventory/booking actions owner-scoped/transactional; document/media buckets private.
- User instruction के अनुसार authenticated device E2E या test bookings/users नहीं चलाए.

## Android build readiness
- Android package com.devboomisafar.app.
- eas.json में preview internal APK और production AAB profiles हैं.
- app.json में extra.eas.projectId absent; actual EAS project link के बिना build शुरू नहीं किया जा सकता. कोई project ID अनुमान से नहीं डाली.
- package-lock.json/yarn.lock/pnpm-lock नहीं मिला. npm install --package-lock-only attempt timed out; lockfile नहीं बना.
- APK नहीं बनाया गया.

## Validation
- node --check backend.js, supabase.js, index.js passed.
- app.json/eas.json/package.json JSON parse passed.
- ZIP integrity passed.
- कोई live database data, users, bookings, payments, या secrets बदले/पढ़े नहीं गए.

## Remaining blockers
1. Supabase Dashboard में Edge Function secrets securely verify/set करें; keys chat में paste न करें.
2. Google Cloud Places API (New), Routes API, billing और server-key restrictions verify करें.
3. EAS project link करके वास्तविक extra.eas.projectId जोड़ें.
4. Network-enabled environment में lockfile बनाकर commit करें; फिर preview APK build करें.
5. Device E2E user की अंतिम अनुमति और app-complete milestone के बाद ही.

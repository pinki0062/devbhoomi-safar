# Devbhoomi Safar – Android Build Blocker Review v160

तारीख: 01 दिसंबर 2026

## v159 archive verification
- ZIP integrity: passed.
- Expo slug: devbhoomi-safar.
- Android package: com.devboomisafar.app.
- app.json में extra.eas.projectId नहीं है.
- eas.json में preview internal APK और production AAB profiles मौजूद हैं.
- package.json dependencies: Expo ~56.0.24, React 19.2.3, React Native 0.85.3 और Supabase JS ^2.57.4.
- package-lock.json मौजूद नहीं है.

## क्या प्रयास किया
- `npm install --package-lock-only --ignore-scripts --no-audit --no-fund` चलाया; registry/dependency resolution 120 सेकंड में पूरा नहीं हुआ. कोई partial/fake lockfile नहीं रखा.
- उपलब्ध environment में EAS CLI preinstalled नहीं मिला.
- किसी Expo account/project ID की पूर्व जानकारी उपलब्ध नहीं; इसलिए EAS project ID अनुमान से नहीं जोड़ा और cloud build शुरू नहीं किया.

## Google Maps / Supabase
- Live Edge Function `google-maps-proxy` ACTIVE, version 4, verify_jwt=true.
- Source में GOOGLE_MAPS_API_KEY और SUPABASE_SERVICE_ROLE_KEY runtime env से पढ़े जाते हैं. Secret values/status देखने का उपलब्ध सुरक्षित API नहीं मिला; कोई secret value नहीं पढ़ी या माँगी.
- Booking RPC `create_taxi_booking_with_quote_server` anon/authenticated EXECUTE=false; body service_role-only guard करती है.
- Source review: `getDrivingRoute()` GPS coordinate fields भेजता है, लेकिन deployed function के `route` branch में वे coordinates इस्तेमाल नहीं होते; route address/place ID से resolve होता है. `create_taxi_booking` branch selected Place IDs/address से server route बनाती है.
- कोई Google Maps live request नहीं भेजी; कोई user/booking/payment data नहीं बदला.

## Security Advisor
- Security checks complete; warnings include two anon-executable SECURITY DEFINER getters (`get_active_advertisements`, `get_platform_service_settings`) and many authenticated SECURITY DEFINER RPCs. These need function-by-function body/authorization review; no blanket revoke was performed because some are intended RPC entry points with internal authorization.
- Leaked-password protection disabled warning also present; it is not a blocker for OTP-only login, but should be revisited if password auth is enabled.

## अगली अनिवार्य निर्भरता
1. Expo account/project में EAS project create/link और exact project ID प्राप्त करना.
2. Network-enabled npm environment से lockfile generate और dependencies reproducibly install करना.
3. Supabase Dashboard में Edge Function secrets configured हैं या नहीं, सुरक्षित तरीके से verify करना; secret values chat में साझा न करें.
4. इसके बाद preview APK build.

## वर्तमान परिणाम
APK अभी नहीं बना. कोई live database write, Edge Function redeploy, secret edit, user test या booking test नहीं किया गया.

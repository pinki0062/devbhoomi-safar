# Devbhoomi Safar — v229 Source & APK Readiness Audit

तारीख: 05 दिसंबर 2026  
जाँचा गया source: `Devbhoomi-Safar-Hotel-v229-Source.zip` (मौजूदा archive; नया ऐप/rebuild नहीं)

## पहचान और build configuration
- Expo app name: `D-SAFAR`
- Android package: `com.devbhoomisafar.app`
- Expo slug: `devbhoomi-safar`
- EAS project ID: `0311583a-5978-4d5f-adcd-8f2b8b551bee`
- Android versionCode: `226` (इस audit में versionCode नहीं बढ़ाया)
- Expo SDK: `~56.0.24`; React `19.2.3`; React Native `0.85.3`
- `eas.json` में preview internal APK profile मौजूद है.
- `package-lock.json` मौजूद है; lockfileVersion 3 है; lockfile root dependencies और package.json dependencies का exact match है.

## इस archive में सत्यापित
- Hotel Booking Chat UI Customer history और Hotel Owner booking screen से खुलती है.
- Chat backend thread create, message fetch/send और Supabase Realtime subscription functions मौजूद हैं.
- Owner का phone-number reveal RPC हटाने वाली migration source में मौजूद है.
- Voice-call database tables और RLS policies source में हैं; Realtime publication में call और signal tables जोड़ने की migration source में है.
- Supabase पर `hotel_booking_calls`, `hotel_booking_call_signals`, `hotel_booking_chat_threads`, `hotel_booking_chat_messages` tables दिखाई दिए; call tables पर RLS enabled और call/signal tables Realtime publication में सत्यापित हुए.
- `customer_get_confirmed_hotel_owner_contact` RPC live database में नहीं मिला.
- App.js, index.js, src/services/backend.js, src/services/supabase.js, src/services/maps.js और app.config.js को TypeScript JSX transpile parser से जाँचा: PASS.
- package.json, package-lock.json, app.json और eas.json JSON parse: PASS.
- Original ZIP integrity test: PASS.

## अभी अधूरा — इसे complete/production-ready न मानें
1. **Hotel voice calling:** WebRTC media connection नहीं है; `react-native-webrtc` package lock में नहीं है. Call/Accept/Reject UI और incoming call lifecycle अभी नहीं हैं.
2. **Incoming call when app backgrounded/closed:** Expo push notifications/FCM credentials और native call UI/foreground handling अभी configured/tested नहीं.
3. **Hotel subscription:** subscription tables backend में मौजूद हैं; owner-facing subscription UI, payment/activation, expiry enforcement और current booking completion guard end-to-end प्रमाणित नहीं.
4. **Hotel booking:** mixed room booking/cancellation/inventory और refund/payment का complete live Android end-to-end test नहीं हुआ.
5. **Taxi:** पुराने audit docs में active fare rules, approved drivers/vehicles और hill windows की कमी दर्ज है. इस archive से live operational readiness प्रमाणित नहीं.
6. **Payments:** payment gateway order creation, webhook signature verification, refunds और payouts production में प्रमाणित नहीं.
7. **Push notifications:** complete FCM/Expo push token registration और secure push sender का end-to-end test प्रमाणित नहीं.
8. **Maps:** Android native Google Maps key EAS environment में configured है या नहीं, इस audit से पुष्टि नहीं. ORS/Google route runtime test फोन पर बाकी.
9. **Security/permissions:** सभी पुराने RLS/RPCs, admin/operator permissions, uploads और role-based journeys का exhaustive penetration test नहीं हुआ.

## APK build प्रयास और blocker
- `npm ci --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=30000` चलाया.
- npm registry DNS resolution error `EAI_AGAIN registry.npmjs.org` आया; dependency install पूरा नहीं हुआ.
- इस runtime में `eas` CLI उपलब्ध नहीं है.
- इसलिए Expo prebuild/native Android compile/EAS cloud build execute नहीं हुआ; कोई APK produce नहीं हुआ.
- APK link या build success का दावा नहीं किया जा सकता.

## अगले अनिवार्य कदम
1. Network-enabled build runner पर `npm ci` सफल कराना.
2. EAS CLI install/login और existing EAS project access verify करना.
3. `GOOGLE_MAPS_ANDROID_API_KEY` तथा आवश्यक EAS environment secrets की presence verify करना; secret values source/chat में न डालना.
4. WebRTC Android native integration, TURN/STUN configuration, call UI और push/incoming-call handling implement करके physical Android devices पर दो-user call test करना.
5. Supabase migrations, booking lifecycle, subscription, RLS और notification flows का staging end-to-end test.
6. उसके बाद preview APK बनाकर install, OTP, Customer/Owner/Admin/Driver, hotel, taxi, route, call और crash tests करना.

## निष्कर्ष
यह archive एक विस्तृत मौजूदा source project है; इसे final production APK नहीं माना जा सकता. Static source checks पास हुए, लेकिन dependency installation और native build नहीं हुए. Voice calling तथा कई production integrations अभी बाकी हैं. Taxi branch/source को इस audit में modify नहीं किया गया.

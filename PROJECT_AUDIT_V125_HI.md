# Devbhoomi Safar — Project Audit v125 (Hindi)

तारीख: 30 November 2026  
आधार: `Devbhoomi-Safar-Expanded-Integration-v124.zip` के वास्तविक source files, module notes और migration folder.

## 1. इस Audit का उद्देश्य
यह दस्तावेज़ v124 ZIP में मौजूद वास्तविक काम और बाकी कार्यों को अलग-अलग दर्ज करता है। यह नया ऐप नहीं है और मौजूदा कोड/फीचर को replace नहीं करता। `INTEGRATION_STATUS_HI.md` में कुछ पुराने चरणों की स्थिति है; उसके बाद v115–v124 तक हुए बदलावों के लिए संबंधित version notes भी पढ़ें।

## 2. ZIP की संरचना और Static Checks
- ZIP में 280 files (extract की गई प्रति में) मिलीं।
- `supabase/migrations/` में 69 SQL migration files मिलीं।
- मुख्य Expo entry: `index.js` → `App.js`.
- मुख्य UI: `App.js` (लगभग 2,659 lines; 209 KB).
- Backend helpers: `src/services/backend.js` (लगभग 974 lines; 49 KB).
- अतिरिक्त services: `src/services/supabase.js`, `src/services/maps.js`.
- `package.json` में Expo SDK 56, React Native 0.85, Supabase JS 2.x और location, image picker, document picker dependencies दर्ज हैं।
- ZIP integrity check: PASS (`unzip -t`).
- `src/services/backend.js` Node syntax check: PASS.
- App.js के JSX/TypeScript transpile check का पूर्व v124 validation: 0 diagnostics.
- ये static/source checks हैं; इनसे Android runtime, SMS, Storage, live booking या payment E2E test साबित नहीं होता।

## 3. वास्तविक रूप से मौजूद मुख्य UI Screens / Flows
App.js में code paths/screens के रूप में निम्न modules मौजूद हैं:
- Home / Panel selection और Hindi-English language selection.
- Customer: Taxi Local/Personal/Outstation, Sharing Search, Hotel listing/booking, Tour, Parcel, History, Profile, Support, Notifications.
- Driver: Registration, Service Area selection, Vehicle registration/list, Documents, Rides, Sharing Trip publish/history, Earnings screens, live-location start/stop flow.
- Hotel Owner: Registration, hotel/location details, rooms, availability, bookings, hotel photos, hotel documents, support chat.
- Admin: Dashboard, approvals, Vehicle Owner review, Driver/Vehicle/Document review, Hotel photo/document review, fares and fare coverage, service areas, bookings, complaints, users, advertisements, tour packages, parcel bookings, audit logs, admin users, security deposits, financial management, payment gateway settings.

स्क्रीन या function का code मौजूद होना live deployment/permission/runtime success के बराबर नहीं है।

## 4. Latest Additions v115–v124
- v115: Driver service-area selection, Admin locality boundary, Online eligibility और district/locality ride matching.
- v116: Sharing Taxi pickup-area authorization.
- v117: Sharing booking validation.
- v118: Sharing cancellation locking/order safety.
- v119: Sharing trip lifecycle/history.
- v120: Sharing notifications, emergency cancellation penalty और partner security deposit controls.
- v121: Driver, Hotel Owner और Vehicle Owner के अलग financial balances, ledger, penalty/recovery और approval gates.
- v122: Driver, Hotel Owner और Vehicle Owner के लिए versioned Hindi/English self-declarations तथा registration/approval gates.
- v123: Admin Payment Gateway settings/transactions foundation.
- v124: Payment Gateway settings पर Owner-only edit guard; Operator finance view read-only; online security-deposit collection को server-side secrets और signed webhooks बनने तक OFF रखने की database guard.

## 5. Payment Gateway की वास्तविक सीमा
- Provider selection (Razorpay/Cashfree/Paytm/Other) और Test/Live selection केवल settings metadata हैं।
- v124 migration online security-deposit collection enable करने से रोकती है।
- Secret और webhook configured नहीं हैं।
- अभी payment order creation, verified callback/webhook, automatic refund या वास्तविक collection नहीं है।
- किसी secret/service-role key को Expo client code में नहीं डालना है।

## 6. Taxi Launch के वास्तविक Blockers
v113 readiness note और उपलब्ध live DB verification के अनुसार:
- 13 districts के अंतर्गत 91 active service localities मौजूद थीं।
- 0 terrain classifications configured; 91 terrain pending.
- 0 active fare rules.
- इसलिए Hilly/Plain × vehicle-category के 10 fare coverage slots अभी तैयार नहीं थे।
- Approved Driver और Approved/Active Vehicle के वास्तविक records भी live launch से पहले चाहिए।
- वास्तविक स्थानीय भूगोल और व्यावसायिक किराये Admin/Project Owner द्वारा confirm किए बिना कोई terrain या fare auto-fill नहीं करना है।

यह live DB snapshot संबंधित v113/v115 notes में दर्ज है; इसे 30 Nov की हर बाद की database state का स्वतः प्रमाण न मानें। Launch से पहले fresh read जरूरी है।

## 7. End-to-End Testing अभी बाकी
- Real phone OTP/SMS provider delivery.
- Driver, Vehicle Owner और Hotel Owner के actual registration/declaration acceptance.
- Admin Owner/Operator permission separation.
- Document/photo uploads, private Storage signed URLs और Admin media review.
- Hotel booking payload (`p_items`) का deployed RPC से match तथा inventory concurrency test.
- Sharing trip booking/cancellation/penalty flows with real test accounts.
- Taxi fare quote, driver dispatch/acceptance, ride status and location on two devices.
- Push notification credentials/token storage/delivery.
- Payment gateway sandbox order + signed webhook + refund flow.
- Android runtime, app permissions, background location and production build.

## 8. Security Notes
- RLS और SECURITY DEFINER RPCs का उद्देश्य role-checked access है; हर RPC की authorization, grants और search_path अलग से audit करनी होगी।
- v124 payment settings/tables पर RLS तथा RPC authorization के checks दर्ज हैं।
- पहले मिले Security Advisor findings में कुछ SECURITY DEFINER functions, RLS-without-policy informational findings और leaked-password protection setting शामिल थे। इन्हें पूरे database के सुरक्षित होने का प्रमाण या अपने-आप exploit नहीं मानें; fresh Security Advisor review और function-by-function review आवश्यक है।
- Document/media buckets private रहने चाहिए; केवल approved customer-visible images के लिए scoped signed URLs.

## 9. अगले विकास चरण का क्रम
1. Fresh live DB read: active service areas, terrain, fare coverage, approved drivers/vehicles.
2. Admin Service Area setup: वास्तविक locality terrain Admin द्वारा confirm कराना.
3. Admin Fare Coverage: सभी लागू vehicle categories के वास्तविक rates भरना और validate करना.
4. Driver/Vehicle Owner/Hotel Owner registration + review flow की E2E validation.
5. Hotel booking, mixed rooms, cancellation and support chat E2E validation.
6. Taxi dispatch, driver app, location privacy and ride lifecycle E2E validation.
7. Notification delivery setup.
8. Payment gateway secure server-side integration (अलग approval और secrets setup के बाद).
9. Full security review, regression tests, final ZIP backup, फिर Android APK build.

## 10. Preservation Rule
यह v125 audit दस्तावेज़ additive है। v124 का `App.js`, backend helpers, migrations और assets हटाए या replace नहीं किए गए। आगे का हर बदलाव इसी existing project पर additive/targeted होना चाहिए।

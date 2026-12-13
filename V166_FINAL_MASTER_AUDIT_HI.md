# DEVBOOMI SAFAR — Final Master Audit (v166)

**Audit date:** 02 December 2026  
**Source:** `Devbhoomi-Safar-Expanded-Integration-v165-Audit-Fix.zip`  
**Android package:** `com.devboomisafar.app`

## 1. v166 में किए गए source सुधार

- Orange + Dark Sky Blue + White brand palette लागू की गई।
- DEVBOOMI SAFAR के लिए नया mountain/road logo, Android app icon, adaptive icon और splash image जोड़ी गई।
- Language selector को top bar से नीचे किया और हर screen पर उपलब्ध रखा। Hindi dictionary में Tour Operator panel label जोड़ा।
- Home advertisement image को 1000×300 (10:3) ratio में दिखाया। Admin image picker पहले से इसी ratio में crop करता है। Black message strip बरकरार है।
- Customer SOS को बड़ा red button बनाया; पुष्टि के बाद Android phone dialer में `112` खोलता है।
- हर screen के bottom Back button को full-width किया।
- Live database में लागू दो security migrations को source migration folder में जोड़ा।
- पहले से मौजूद Tour Operator document upload bug fix (v165) सुरक्षित रखा: profile query अब `id,user_id,verification_status` चुनती है।

## 2. Automated source checks

- Root app और service code के 7 JS/TS source files का TypeScript JSX transpile: **0 syntax errors**.
- `App.js` के backend imports: **142**; backend exports: **142**; missing exports: **0**.
- `app.json` और `package.json`: valid JSON.
- Relative source imports: कोई missing path नहीं मिला।
- ZIP integrity: **PASS** (final archive test में कोई error नहीं मिला)।
- यह static validation है; Android device runtime test का विकल्प नहीं।

## 3. Live Supabase snapshot

Project status पहले की जाँच में `ACTIVE_HEALTHY` था। इस audit में database records/booking/inventory/payment data नहीं बदला गया।

| क्षेत्र | Live स्थिति |
|---|---:|
| Service areas | 91 total, 91 active |
| Hotels | 1 total, 0 approved |
| Hotel rooms | 1 total, 1 active |
| Tour packages | 4 active/approved |
| Fare rules | 0 total, 0 active |
| Advertisements | 0 |
| Parcel bookings | 0 |

Live active tour packages: Char Dham Yatra (₹25,000 adult / ₹12,500 child, 10 days), Badrinath Yatra (₹9,000 / ₹4,500, 4 days), Kedarnath Yatra (₹10,000 / ₹5,000, 4 days), Uttarakhand Custom Personal Tour (₹15,000 / ₹7,500, 5 days).

### Platform service switches

- ON: Hotel, Tour Packages, Tour Operator.
- OFF: Local Taxi, Outstation Taxi, Sharing Taxi, Parcel.

Taxi switches OFF हैं और fare_rules में कोई active rule नहीं है। इसलिए taxi booking को चालू करना सुरक्षित नहीं होगा; वास्तविक Admin-approved fares पहले भरने होंगे। Parcel service भी अभी OFF है।

### Payment configuration

- Provider: `none`
- Environment: `test`
- Connection: `not_connected`
- Secret configured: `false`
- Webhook configured: `false`
- Security deposit online collection: `false`

इसलिए online UPI/card payment, automated refund, driver/hotel settlement या online security-deposit collection को live/working नहीं कहा जा सकता। Gateway provider, server secrets और signed webhook setup बाकी हैं।

## 4. Storage / RLS समीक्षा

Six private buckets मिले: driver-documents, tour-operator-documents, hotel-documents, hotel-images, advertisement-images, hotel-chat-private. Owner-folder upload/read paths app source से policies के अनुरूप हैं। Approved hotel/ad images के लिए scoped read policies मौजूद हैं; private verification documents public bucket में नहीं हैं। वास्तविक signed upload/download device test अभी बाकी है।

Hotel owner self-approval/ownership transfer रोकने वाला live trigger लागू है और owner-role test transaction में approval status pending ही रहा। Existing public tables से anon/authenticated के TRUNCATE, TRIGGER, REFERENCES और MAINTAIN privileges हटाए गए। `postgres` role के future-table defaults भी सुरक्षित किए गए। `supabase_admin` के future-table default privileges अभी अलग से सीमित नहीं हो पाए थे।

## 5. Master checklist — source बनाम launch readiness

| Checklist group | Audit result |
|---|---|
| Home branding/theme/logo | v166 में source update किया; device rendering test बाकी |
| Hindi/English | Language switch global है; सभी labels/messages का पूर्ण अनुवाद अभी नहीं |
| OTP login | Supabase OTP source मौजूद; SMS provider delivery और real phone test बाकी |
| Customer profile | Name edit path मौजूद; email/profile photo जैसे fields अधूरे |
| Local/outstation taxi | Booking/fare/map source मौजूद; service OFF और fare rules शून्य |
| Sharing taxi | 2-hour guard, seat locking/atomic booking source मौजूद; service OFF; end-to-end test बाकी |
| SOS | 112 dialer action v166 में जोड़ा; emergency contacts और ride-specific SOS workflow बाकी |
| Hotel booking | Inventory hold/expiry और double-booking protection source/backend मौजूद; live approved hotels शून्य |
| Hotel owner earnings | Full earnings/settlement screen अभी अधूरी |
| Tour packages | Booking flow और 4 approved packages live; separate Gangotri/Yamunotri packages और live booking test बाकी |
| Parcel | Basic booking/admin workflow source मौजूद; service OFF; weight/size/photo/delivery proof flow अधूरा |
| Driver panel | Registration, documents, approval, rides/location source मौजूद; driver/device test बाकी |
| Driver earnings | Current summary gross completed taxi fares तक सीमित; sharing, payout, daily/weekly/monthly settlement पूर्ण नहीं |
| Admin | Permissions, approvals, fare, service areas, ads, tourism, complaints, finance/security deposit/audit source मौजूद; live end-to-end tests बाकी |
| Advertisements | Admin upload/approval/feed source मौजूद; currently 0 ads |
| Notifications | In-app notification + realtime source मौजूद; `expo-notifications` dependency नहीं, इसलिए push notification integration/device test बाकी |
| Maps | Proxy Edge Function active; pickup/geocoding/route-distance source मौजूद; embedded in-app map view नहीं (native map package absent), Google API key, billing/restrictions और real device route test बाकी |
| Privacy/Terms/About/Contact | Dedicated completed in-app pages और confirmed contact details बाकी |
| Online payments/refunds/settlements | Not connected; production integration blocked |
| Backups/recovery | Supabase backup/PITR recovery drill इस audit से verify नहीं हुई |
| Android APK | Build नहीं हुआ; Expo/EAS linking और build prerequisites बाकी |

## 6. Security Advisor — unresolved findings

Current warning-level findings:
- 2 anon-callable SECURITY DEFINER read RPCs (`get_active_advertisements`, `get_platform_service_settings`); these appear to serve intentionally public, filtered data and need function-body review, not blanket revoke.
- 102 authenticated-callable SECURITY DEFINER RPCs; each must retain correct internal role/permission checks. Do not blanket revoke because app workflows depend on them.
- Leaked Password Protection disabled in Supabase Auth; enable before public launch.
- 22 multiple-permissive-policy performance findings; optimize only after checking policy semantics.
- 5 RLS-enabled/no-policy tables are RPC-mediated/private by design candidates and need documented confirmation.

## 7. Migration source drift — important release risk

Live migration history contains **149 applied migrations**. The project archive originally had 80 SQL migration files; v166 now contains 82 after adding the two latest live security migrations. The archive still does not contain all 149 historical SQL files. The 82 local files currently have 21 distinct filename prefixes and 4 duplicate-prefix groups (including 55 files beginning `20261130_...`, 6 beginning `20261201_...`, and two files sharing `20261130181600`). Therefore this migration folder must **not** be replayed with `supabase db push` or used as a clean restore source until the complete history is reconciled. No migrations were replayed during this audit.

## 8. APK build blockers

The source has an EAS preview profile configured for APK, but this working environment has:
- no `eas` CLI installed,
- no Expo/EAS login token or linked account available,
- no `extra.eas.projectId` in `app.json`,
- no package lockfile (`package-lock.json`, `yarn.lock`, or `pnpm-lock.yaml`),
- no Android SDK/ADB installed for local APK build.

A package-lock-only install was attempted but timed out; no fake/incomplete lockfile was created. A real EAS project must be linked under the user's Expo account, then a reproducible lockfile generated and the cloud APK build run. Do not send Expo password, OTP, or access token in chat.

## 9. Final status

**v166 source audit/fixes: prepared.**  
**Production-ready status: NOT YET.**  
**APK: NOT BUILT.**

The APK must wait for the listed live configuration, missing checklist features, test coverage and EAS account/project linking. Building now would create a test artifact with taxi/parcel/payment functions disabled and no approved live hotel listings.

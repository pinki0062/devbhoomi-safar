# Devbhoomi Safar — Integration Status

## इस build में जुड़े backend flows
### Customer
- Supabase phone OTP login, session persistence, profile save
- Local/personal/outstation taxi booking request
- Approved tour packages और tour booking RPC
- Approved hotels और existing multi-room hotel booking RPC
- Parcel booking, complaint submission, taxi/hotel/tour/parcel history
- Sharing trips खोजकर seats book करना

### Driver
- Driver profile application (pending approval)
- Driver के अपने vehicle records बनाना और सूची देखना
- अपने approved vehicle record की ID चुनकर sharing trip publish करना
- Sharing trip में 2 घंटे की minimum advance validation

### Hotel Owner
- Hotel application submit करना (pending approval)
- अपने hotel के room records जोड़ना
- अपने room inventory/date-wise availability को existing RPC से update करना
- Hotel bookings देखना और existing confirm/reject RPC चलाना

### Admin
- Pending driver/hotel applications देखना और existing secured approval RPC से approve/reject करना
- Fare rules देखना और नया fare rule submit करना
- Bookings, complaints और profiles की read-only list देखना

## अभी बाकी — इनको पूर्ण/चलता हुआ न मानें
- Driver document upload, ride request accept/reject, online/offline toggle, earnings/payouts
- Vehicle approval UI; sharing trip RPC में vehicle/driver approval checks लागू हो सकते हैं
- Hotel photos/documents upload, full booking calendar, earnings/reports, cancellation workflow screens
- Admin ads management, operator account management, full fare edit/delete, service-area controls, finance/refunds, full audit tools
- Customer taxi में vehicle category अभी booking request के रूप में जाती है; driver/vehicle assignment बाद में होना चाहिए
- Online payment gateway: provider/account, merchant keys, secure server-side order creation, webhook verification और refunds अभी configured नहीं हैं. `pay_at_hotel` online payment नहीं है।
- Maps/location: provider/API key, permission prompts, route/distance, fare calculation validation और live tracking अभी configured नहीं हैं।
- Push notifications: Expo project ID, FCM/APNs credentials, token storage और secure push sender/Edge Function अभी configured नहीं हैं।
- Emergency SOS केवल 112 call guidance है; automatic police integration नहीं है।

## जरूरी live checks
Static JavaScript syntax और ZIP integrity checks किए गए हैं। लेकिन Supabase SMS delivery, RLS, RPC return values, actual bookings, Android device run, payment callbacks और push delivery अभी real project/device पर test नहीं किए गए।
Hotel booking के `p_items` JSON को deployed `create_hotel_booking` function से मिलाकर test करना जरूरी है।
Supabase Phone Auth में SMS provider active होना चाहिए। Mobile app में केवल publishable key है; service_role/secret key नहीं।

## नई additive SQL migration
`supabase/migrations/20261129_add_booking_vehicle_category.sql` bookings में `vehicle_category` column जोड़ती है।
इसे Supabase SQL Editor में चलाने के बाद ही taxi category field वाला updated App.js इस्तेमाल करें।
यह `vehicle_id` को नहीं बदलती; वह assigned vehicle record के लिए बनी रहती है।

## 29 Nov 2026 – Hotel photo display (increment 1)
- Added customer hotel-listing support for a cover photo URL generated from the private `hotel-images` bucket.
- The app selects only image records with `approval_status = 'approved'` and prioritizes `is_cover = true`.
- Added migration `20261129_public_approved_hotel_photos.sql` to let customers read only approved image metadata and create signed URLs only for files belonging to approved hotels.
- Hotel documents remain private. No bucket was made public.
- IMPORTANT: Apply the new SQL migration in Supabase before testing this feature. It does not implement owner photo upload yet. Live Supabase/RLS/storage and Android tests are still pending.

## 29 Nov 2026 – Hotel owner photo upload service (increment 2)
- Added `uploadMyHotelImage()` in `src/services/backend.js` to upload an owner's selected local image to the private `hotel-images` bucket under `<auth.uid>/<hotel_id>/...`.
- The function verifies hotel ownership, then inserts a `hotel_images` metadata row with `approval_status='pending'`; if metadata insertion fails, it attempts to remove the uploaded object.
- Added `getMyHotelImages()` for the owner's photo list with short-lived signed URLs.
- Customer hotel listing now signs URLs for every approved photo, prioritizes the cover photo, and returns `hotel_images[]` plus `cover_image_url`.
- This increment adds backend services only. The Expo photo-picker UI, Admin approve/reject photo controls, and live Supabase/Android tests are still pending. The `hotel-images` bucket remains private.


## V6 – Hotel owner photo picker (2026-11-29)
- Added Hotel Photos entry to the hotel-owner menu.
- Added gallery permission request, single-image selection, preview, upload action, and pending-status list.
- Uses existing `uploadMyHotelImage` / `getMyHotelImages` backend functions and private `hotel-images` bucket.
- Added `expo-image-picker` dependency (`~56.0.13`).
- Not yet verified on a physical Android device or against live Supabase Storage; confirm Expo SDK package compatibility and test authenticated owner upload before production.


## 30 Nov 2026 – Admin hotel media review (increment 3)
- Added Admin panel entries for pending hotel photo review and hotel document review.
- Added signed, short-lived preview URLs for private hotel images/documents; storage buckets remain private.
- Added Admin-checked SECURITY DEFINER RPC migration for listing and approving/rejecting hotel media.
- Approval actions are limited to active rows in `admin_accounts`; only `approved` / `rejected` states are accepted.
- Apply `supabase/migrations/20261130_admin_hotel_media_review.sql` in Supabase SQL Editor before using these screens.
- Static checks: `node --check` passed for App.js and src/services/backend.js; ZIP integrity check passed.
- Not yet verified: deployed table/column compatibility, Supabase RLS/storage policies, real Admin account permissions, document preview on Android, and live approval visibility.

## Remaining work (not complete yet)
- Hotel owner document-picker/upload UI and hotel support chat with photo/file attachments.
- Hotel booking calendar, multi-room/mixed-room UI, cancellation/refund and payment gateway integration.
- Admin ads, operator permissions, service-area controls, finance/refunds and audit workflows.
- Taxi: driver document upload/review, vehicle approval, ride dispatch/accept/reject, online/offline, driver earnings/payouts, fare calculation and map/live-location integration.
- Live Supabase and Android end-to-end tests remain required.

## 30 Nov 2026 – V8 Admin review navigation fix
- Fixed Admin menu routing so Hotel Photo Review loads pending photo rows through `getAdminPendingHotelImages()`.
- Fixed Admin menu routing so Hotel Document Review loads pending document rows through `getAdminPendingHotelDocuments()`.
- Added explicit section-to-screen mapping for Admin approvals, photo review, document review, fares, bookings, complaints and users. Previously the review menu entries could route to an empty generic list because the loader did not fetch their data.
- Static validation: `node --check App.js` and `node --check src/services/backend.js` passed.
- Live Supabase RPC, bucket signed-URL and Android UI tests are still pending; this change is not represented as production-verified.

## चरण 2 अपडेट — Hotel Owner Document Upload (30 Nov 2026)

- Hotel Owner menu में `होटल के दस्तावेज़ / Hotel Documents` जोड़ा गया।
- होटल चुनकर PDF/JPG/PNG/WEBP दस्तावेज़ चुनने, document type दर्ज करने और private `hotel-documents` bucket में upload करने का UI जोड़ा गया।
- Upload metadata `hotel_documents` में `review_status = pending` के साथ backend helper के माध्यम से save होता है।
- Owner को अपने अपलोड किए दस्तावेज़ों की review स्थिति दिखाई जाती है।
- 10 MB सीमा backend helper में लागू है।
- `expo-document-picker` dependency जोड़ी गई।

जाँच: `node --check App.js` और `node --check src/services/backend.js` पास। ZIP integrity check आवश्यक। वास्तविक Expo install/Android और Supabase upload अभी device/backend credentials पर verify करना बाकी है।

## 30 Nov 2026 — Hotel Owner/Admin Support Chat
- Added Hotel Owner and Admin support chat navigation.
- Added per-hotel support thread and message list UI.
- Added text messages and private photo/PDF/document attachment upload (10 MB cap).
- Added signed attachment links and RLS-backed private storage.
- Required Supabase migration: `supabase/migrations/20261130_hotel_support_chat.sql`.
- Live Supabase RLS, storage, and Android upload tests are still required.


## V20 — Admin Service Areas
Owner-only district/locality controls and Auto enable/disable configuration added. Apply `supabase/migrations/20261130_admin_service_areas.sql`. Taxi booking/fare enforcement remains a required follow-up.

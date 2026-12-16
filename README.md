# Devbhoomi Safar

This ZIP keeps the previous app files and adds backend wiring in `App.js` and `src/services/backend.js`.
The previous App.js is preserved at `backup/App.before_role_integrations.js`.

Read `INTEGRATION_STATUS_HI.md` before testing. It lists what is wired and what still needs provider credentials, server functions, or live verification.

Run `npm install`, then `npx expo start -c`. Supabase Phone Auth/SMS provider must be enabled. Never add a Supabase service_role key to the mobile app.


## Latest update: v105
Driver Profile, Driver Document और Vehicle rejection पर Admin reason अब required है। Driver panel में rejection note दिखता है ताकि सही जानकारी/दस्तावेज़ दोबारा जमा किए जा सकें। Details: `README_V105_HI.md` और `DRIVER_REJECTION_REASON_RESUBMISSION_V105_HI.md`.

## v106 — Driver review notifications
Admin Driver profile approval/rejection/suspension, document review और vehicle review पर संबंधित Driver को मौजूदा Notifications panel में server-side notification मिलेगी। Rejection reason शामिल रहता है। देखें `DRIVER_REVIEW_NOTIFICATIONS_V106_HI.md`.

## v107 — Driver onboarding & notification test plan
- Added `DRIVER_ONBOARDING_NOTIFICATION_TEST_V107_HI.md` with a safe end-to-end checklist.
- Live Supabase review confirms own-user notification RLS, Realtime publication membership, and server-side notification inserts in all three Driver review RPCs.
- No fake Driver or test records were created. Real end-to-end validation remains pending until a genuine controlled Driver OTP onboarding session is available.
- No hotel module changes.

## v108 — Taxi Minimum Fare
- Admin Fare Management now includes a Minimum Fare amount and lists/edits it with each rule.
- Server-side fare quote applies a minimum-fare adjustment before adding toll, parking and permit amounts.
- Taxi is included in the vehicle category picker.
- Old fare-save RPC signature remains as a compatibility wrapper with minimum fare 0. No rates were invented or activated; all 91 active service areas remain awaiting confirmed Hilly/Plain classification.
- See `ADMIN_MINIMUM_FARE_V108_HI.md` and `supabase/migrations/20261130181600_taxi_minimum_fare_v108.sql`.

## v109 — Admin Fare Coverage Matrix
- Admin Fare Management में Hilly/Plain × Scooter/Bike/Car/Auto/Taxi के 10 fare combinations की Active/Inactive/Missing coverage matrix जोड़ी गई।
- Matrix existing permission-checked fare listing RPC से refresh होती है; कोई नया किराया या Terrain classification स्वतः नहीं भरा गया।
- See `ADMIN_FARE_COVERAGE_MATRIX_V109_HI.md`.

## v110 — District-wise Service Area Review
- Admin Service Area Management now groups existing localities by district.
- District cards show active, hilly, plain, pending-terrain and inactive counts.
- Admin can select/deselect all active localities within one district for an intentional bulk terrain action.
- District selection does not classify or save anything by itself; explicit Hilly/Plain action is still required.
- No terrain values were guessed or changed. Live database currently has 91 active localities across 13 districts, all terrain-unclassified.
- No Supabase migration was needed; existing permission-checked RPCs are reused.

## v111 — Pending Terrain Search
- Admin Service Areas now supports district/locality search and a Pending Terrain Only filter.
- Filter applies only to Active areas with missing/invalid terrain; inactive areas remain visible in the full list.
- No automatic terrain assignment or database data changes were made.
- See `ADMIN_PENDING_TERRAIN_SEARCH_V111_HI.md`.

## v112 Admin Terrain Bulk Confirmation
- Bulk Hilly/Plain update से पहले confirmation dialog जोड़ा गया है।
- Supabase के मौजूदा permission-checked और audit-logged RPC का पुनः उपयोग; DB schema change नहीं।
- विवरण: `ADMIN_TERRAIN_BULK_CONFIRMATION_V112_HI.md`.

## v113 – Admin Taxi Launch Checklist
- Admin Taxi Setup Readiness now shows terrain completion, 10-slot fare coverage, approved drivers, and approved/active vehicles.
- Fare coverage is computed from live admin fare-rule data; no demo fares or automatic terrain assignments are created.
- See `ADMIN_TAXI_LAUNCH_CHECKLIST_V113_HI.md`.

## v114 — Driver Service Area & Approval (30 Nov 2026)
- Driver और Admin दोनों के Service Area चयन को उत्तराखंड के सभी 13 जिलों के अनुसार group किया गया; locality search जोड़ी गई।
- केवल Supabase से उपलब्ध Active localities दिखती हैं; कोई locality या terrain अनुमान से नहीं जोड़ा गया।
- Admin द्वारा Driver Approval अब effective Service Area के बिना नहीं हो सकता; latest approved documents और approved vehicle की मौजूदा शर्तें भी लागू हैं।
- Supabase audit metadata में approval के समय effective service-area count दर्ज होता है।

## v115 — Driver Service Area Online Gate & District-aware Ride Matching
See `DRIVER_SERVICE_AREA_ONLINE_RIDE_MATCHING_V115_HI.md`. Drivers must save their own active service areas; Admin allocations are enforced as a hard boundary. Online gating and ride feed/accept now validate the saved areas and match both district and locality. All 13 Uttarakhand districts remain in the picker.


## v116 — Sharing Taxi Pickup Area Authorization
- Driver must choose an active, saved and Admin-authorized pickup Service Area before publishing a Sharing Trip.
- Pickup district/locality is stored with each new trip and shown in trip listings.
- Legacy create-sharing-trip RPC signatures are no longer executable by clients.
- See `SHARING_TAXI_PICKUP_AREA_AUTHORIZATION_V116_HI.md`.

## v117 Sharing Taxi Customer Booking
- Customer feed uses the secure `customer_list_available_sharing_trips()` RPC.
- Booking revalidates driver approval/online state, active approved vehicle, active authorized pickup area, departure window, and seats under a row lock.
- Seat decrement and booking insert are atomic; 2-hour advance rule remains.
- See `SHARING_CUSTOMER_BOOKING_VALIDATION_V117_HI.md`.

### v118 — Sharing Taxi Cancellation Safety
- Consistent Trip-before-Booking row locking for customer cancellation.
- Confirmed-only cancellation and exactly-once seat release.
- Driver trip cancellation records cancelled booking/seat counts and preserves passenger notifications.
- See `SHARING_BOOKING_CANCELLATION_LOCKING_V118_HI.md` and migration `supabase/migrations/20261130_sharing_booking_cancellation_lock_order_v118.sql`.

## v119 — Sharing Taxi Trip Lifecycle & History
- Customer booking history now includes pickup district/locality and localized booking/trip statuses.
- Driver sharing-trip history now includes confirmed and cancelled booking/seat totals.
- Supabase RPC permissions verified: authenticated only, anon denied.
- See `SHARING_TRIP_LIFECYCLE_HISTORY_V119_HI.md` and migration `20261130_sharing_trip_lifecycle_history_v119.sql`.

## v120 — Sharing Notifications, Emergency Penalty & Partner Security Deposit
- Linked Sharing Taxi notifications now store entity_type/entity_id/metadata and open the related customer history or driver trip list.
- Driver emergency cancellation is routed through a dedicated RPC with required reason and a 70% penalty on total confirmed booking amount. Security deposit is debited first; remaining amount is recorded for future payout recovery.
- Added Admin Owner controlled Driver/Hotel Owner security deposit toggle and amounts, Admin-verified deposit ledger, and approval gates.
- Added payout recovery RPC for future settlement integration. Payment gateway automation and actual payout settlement wiring remain pending.
- Details: `SHARING_NOTIFICATIONS_PENALTY_SECURITY_DEPOSIT_V120_HI.md`.

## v121 Admin Financial Management
- Security and penalty accounting now supports Driver, Hotel Owner, and separate Car/Vehicle Owner accounts.
- Per-user, per-partner-type balances are isolated (one person can hold more than one partner role without mixing balances).
- Admin Financial Management screen includes partner summaries, current security balances, outstanding penalties, latest ledger entries, and reason-required manual penalty entry.
- Security Deposit settings include independent Driver, Hotel Owner, and Vehicle Owner amounts.
- Admin can assign an optional separate Car Owner to a vehicle; owner-linked vehicle approval/activation requires the Vehicle Owner deposit when the setting is enabled.
- See `ADMIN_FINANCIAL_MANAGEMENT_ALL_PARTNERS_V121_HI.md` for details and limitations.

## v122 — Partner Self-Declaration & Registration Gate
- Driver, Hotel Owner and Vehicle Owner must read and accept the current role-specific self-declaration before registration. The accepted language and version are recorded server-side.
- Hindi and English declaration text is versioned in Supabase; the app displays the selected language and acceptance is recorded with a document snapshot.
- Database triggers block Driver, Hotel Owner and Vehicle Owner registration when the corresponding declaration has not been accepted.
- Vehicle registration distinguishes self-owned vehicles from vehicles owned by another person. Driver and Vehicle Owner declarations/accounts are separate; Admin links a different owner.
- Vehicle Owner profiles have a separate Admin verification queue. Vehicle activation/approval requires an Admin-approved owner; Security Deposit requirements remain role-specific.
- See `PARTNER_SELF_DECLARATION_REGISTRATION_V122_HI.md` and `supabase/migrations/20261130_v122_partner_self_declaration_migration_notes.sql`.


## v123 — Payment Gateway Settings Foundation
- Admin Payment Gateway Settings screen added for provider, Test/Live preference, metadata and per-partner deposit collection preferences.
- Database tables/RPCs prepared for secure settings and transaction history; Admin Owner-only save and Finance/Owner read permissions.
- Secrets are not stored in the app; Gateway is NOT connected or Active. No fake transactions/payments were created.
- See `PAYMENT_GATEWAY_SETTINGS_V123_HI.md` and `supabase/migrations/20261130_payment_gateway_settings_v123.sql`.


## v124 — Payment Gateway Admin Integration & Deposit Collection Lock
- Reused the existing v123 Payment Gateway Admin screen and RPC helpers; no duplicate screen or parallel payment system was created.
- Finance Operators can view gateway settings and transaction history read-only. Only the active Admin Owner can edit settings.
- Online Security Deposit collection remains OFF in the app and is now locked by the additive v124 SQL migration until trusted server-side secrets and signed webhook verification are implemented.
- Provider and Test/Live selections remain metadata only; no payment is activated and no fake success/refund records are created.
- Apply `supabase/migrations/20261130_payment_gateway_deposit_collection_lock_v124.sql` in Supabase before relying on the database-side lock.
- See `PAYMENT_GATEWAY_ADMIN_INTEGRATION_V124_HI.md` for verification steps and limitations.


## v374 — Sharing Trip Admin Terrain Fare
- Sharing Trip route fare no longer hard-codes the Hilly fare slab.
- Backend resolves the pickup locality to its active Admin Service Area (or uses the supplied active Service Area ID), then selects the active Admin fare rule for that area's Hilly/Plain classification and the vehicle's approved RTO fare category.
- The resolved pickup Service Area ID, district and locality are saved on the trip; fare-rule ID, terrain, rate and route-fare basis are recorded in audit metadata.
- Google-verified route distance, existing approved vehicle checks, seat-layout wrapper, 2-hour departure guard, hill driving-time trigger, fare cutoff and seat-booking transaction logic remain in place.
- No APK was built. Real driver/customer end-to-end fare and booking tests are still required.
- Migration: `supabase/migrations/20261216055957_sharing_trip_admin_pickup_terrain_fare_v374.sql`.

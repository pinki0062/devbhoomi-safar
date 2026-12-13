# Devbhoomi Safar — Consolidated Source Work v272

Date: 08 Dec 2026
Base: user-provided v271 ZIP
Package: com.devboomisafar.app
Android versionCode: 272

## Changes included in this ZIP
- Replaced the Admin Security Deposit screen with a Subscription Management handoff.
- Added `supabase/migrations/20261208140000_retire_security_deposit_gate_v272.sql`.
  - Turns off new partner security-deposit collection flags where the settings rows exist.
  - Replaces the hotel approval RPC without the Security Deposit balance gate.
  - Preserves the existing hotel document, photo and future-room-inventory approval checks.
  - Preserves historical partner security ledger rows.
- Updated Android versionCode to 272.
- Existing modules and historical migrations are retained.

## Master checklist — source inspection status
| Requirement | Status | Notes |
|---|---|---|
| Source ZIP backup | Done | This archive is the consolidated working backup. |
| Package ID | Done | `com.devboomisafar.app` retained. |
| Version code | Done | 272. |
| Admin deposit collection UI | Source changed | Old collection UI replaced with subscription handoff. |
| Hotel approval deposit gate | Migration added, not applied | Must apply to Supabase and verify against live schema. |
| Historical deposit ledger | Preserved | No historic rows deleted. |
| Subscription lifecycle/admin plans | Pending | Existing subscription code needs full flow review and live billing QA. |
| Local Taxi booking | Pending live QA | Source presence is not proof of a successful booking. |
| Personal Taxi route/fare | Pending live QA | Requires Maps and backend test. |
| Sharing vehicle/seat booking | Pending | Seat-layout and seat-number RPC migrations in this source are explicitly DRAFT and not safe to promote without review, RLS/grants and tests. |
| Sharing fare cutoff | Source migration exists | Must verify migration applied and test cutoff with real bookings. |
| Home Pickup acceptance/payment | Pending live QA | Must verify separate driver acceptance, ₹100 adjustment and ₹12/km/person round-trip charge. |
| OTP verification | Pending live QA | Requires real SMS provider credentials and delivery test. |
| Google Maps/GPS | Pending live QA | Requires valid Maps key/billing and physical-device location/route test. |
| Driver live location | Pending live QA | Requires two-device test during an active trip. |
| RC OCR native ML Kit | Not implemented | `App.js` contains no ML Kit/TextRecognition integration; native Android build and Admin approval test required. |
| Supabase backend errors | Pending | Apply migrations in order and inspect live function/RLS logs. |
| Hotel booking/inventory | Pending live QA | Existing code retained; booking and availability flow not device-tested. |
| Parcel OTP/photo/signature | Pending live QA | Existing code and migrations retained; end-to-end proof test required. |
| Android build/install | Not performed | No APK is included or claimed. |

## Important deployment notes
1. Review and apply the new v272 migration to the correct Supabase project before testing.
2. Do not apply the two `v253_draft` sharing-seat migrations to production yet. They explicitly defer grants/RLS review and QA.
3. The source archive cannot prove live OTP, GPS, route, Supabase, hotel or parcel behaviour. Those checks require the configured backend, provider credentials and physical Android devices.

## v274 source recovery and reconciliation (8 Dec 2026)
- Working copy recovered from the retained v272 source archive; no replacement project created.
- `app.json`: Android package set to `com.devboomisafar.app`; `versionCode` set to 274.
- Sharing search: date/time validation now parses both `YYYY-MM-DD` and `DD-MM-YYYY`, validates actual calendar dates, and compares the complete local date-time against each trip.
- Sharing customer UI: removed the global free-text seat count; seat choices are generated per vehicle from its current `available_seats` (1..available, capped at 12).
- Added `20261208160000_sync_sharing_booking_home_pickup_rpc_v274.sql` to reconcile source history with the live four-argument `book_sharing_seats(uuid,integer,text,text)` function. The live function was inspected with `pg_get_functiondef`; this migration was NOT applied because the function is already deployed.
- The source's cancellation migration remains present. Live definitions for driver Home Pickup decision, ₹100 advance receipt, and customer distance calculation were inspected; no live-device acceptance/payment test has been performed.
- Validation so far: `app.json` parses and package/version values match; `src/services/backend.js` passes `node --check`. No `node_modules` directory is present, so full Expo/Babel build validation was not possible in this recovery session.
- Still pending: native calendar/time picker, native offline ML Kit RC OCR, real SMS OTP, Google Maps/GPS on Android, driver live-location two-device test, complete booking and hotel/parcel E2E, and release build/install verification.
- No ZIP or APK created in this recovery step.

## v274 cross-panel audit — live tracking, payment, Driver, Customer, Admin, Parcel (8 Dec 2026)

### Confirmed in recovered source
- Driver app registers `devbhoomi-taxi-background-location` at module scope with `TaskManager.defineTask` and uses `expo-location` background updates for the active Taxi/Sharing ride. It uploads through `driver_update_taxi_live_location` / `driver_update_shared_taxi_live_location`, checks whether sharing is still active, and stops updates when the ride is no longer active.
- `app.json` includes Android coarse/fine/background location and foreground-service permissions; the `expo-location` plugin enables Android background location and foreground service.
- Customer UI has Taxi and Sharing driver-location map views; Admin UI can request a booking's driver location and refresh it every 15 seconds.
- Driver ride accept / Sharing booking accept attempts to start location sharing; trip completion calls the stop flow.
- Payment UI exposes provider selection and reports whether a secret and webhook are configured. The live `admin_save_payment_gateway_settings` SQL explicitly keeps `connection_status` to `not_connected` or `disabled`, and writes `secret_configured=false`, `webhook_configured=false`. Therefore this is configuration/status UI, NOT a live Razorpay/Cashfree/Paytm checkout integration.
- Subscription payment requests are reviewed manually by Admin through `admin_review_driver_subscription_payment`; no verified gateway order/signature/webhook flow was found in the inspected functions.
- Parcel UI explicitly tells users that driver handover/delivery OTP and Sender/Receiver live tracking are not active. Parcel delivery proof currently uses an image selected by Admin and `admin_mark_parcel_delivered`; it is not a Driver OTP + recipient signature workflow.

### Live Supabase schema inspection
- `parcel_bookings` has pickup/drop text and coordinates, status, quoted price, delivered timestamp, delivery proof path, and shared trip link. It has no dedicated pickup OTP, delivery OTP, OTP verification timestamps, driver assignment field, sender/receiver live-location fields, or signature field in the inspected column list.
- Taxi and Sharing live-location tables exist with latitude/longitude, accuracy, heading, speed, update timestamps; Sharing also has `expires_at`.
- `payment_gateway_settings` stores provider/environment/status and boolean secret/webhook configured flags; it does not expose secrets to the client.

### Status — do not mark as complete yet
- Driver/Customer/Admin panels: source workflows exist, but cross-panel end-to-end testing is pending.
- Live Taxi/Sharing tracking: source implementation and Android permission configuration exist; physical-device background tracking, battery/permission behaviour, customer freshness and Admin visibility are untested.
- Parcel: pickup/delivery OTP, recipient signature and sender/receiver live tracking are not implemented in the inspected source/schema.
- Payments: live online gateway integration is not implemented/configured; manual subscription review exists.
- No live payment, OTP, Maps/GPS, parcel handover, two-device tracking or full E2E test is claimed.

### v274 Parcel assignment and proof security follow-up (8 Dec 2026)
- Re-inspected live `parcel_bookings` columns, foreign keys, RLS policies and related SQL RPCs.
- Live table currently has `customer_id`, pickup/drop details and coordinates, `status`, `quoted_price`, `delivered_at`, `delivery_proof_path`, and `shared_trip_id`; it has no `driver_id`, OTP state, OTP verified timestamps, signature field or parcel live-location fields.
- Live RLS policies permit customer INSERT only for their own `pending` unquoted booking; customer SELECT is own-booking only; Admin SELECT is permission-scoped. There is no Driver parcel policy or Driver parcel assignment RPC in the inspected live functions.
- The current customer booking code writes `shared_trip_id` and the current Parcel UI selects a scheduled shared trip. The unpromoted v253 draft migration separately adds a `sharing_trip_id` column and cargo-zone references. This naming/relationship mismatch must be reconciled before any migration is promoted; do not apply the draft as-is.
- Existing `admin_update_parcel_booking` is an Admin-only state transition function; it does not assign a Driver. Existing delivery proof RPC is Admin-only. No safe driver pickup/delivery OTP workflow can be added until assignment authority, recipient phone source, rate limiting, OTP hash/expiry/attempt storage, and driver/customer access are defined server-side.
- No parcel schema or production data was changed in this follow-up. No payment gateway or parcel OTP is claimed as implemented.

### v274 follow-up — Parcel driver route linkage review (8 Dec 2026)
- Confirmed live `shared_taxi_trips` includes `driver_id`, `vehicle_id`, route, departure time and trip status. Since current Parcel booking requires a `shared_trip_id`, the assigned route driver can potentially be derived through `parcel_bookings.shared_trip_id -> shared_taxi_trips.id -> shared_taxi_trips.driver_id` rather than trusting a client-supplied driver ID.
- This is only a possible assignment source, not an implemented Parcel assignment workflow: current Admin Parcel screen still controls quote/status, no Driver Parcel list/accept/pickup/delivery screen was found, and no parcel-specific OTP/signature/live-location records or RPCs exist.
- Safe next implementation must validate the linked trip is still eligible, ensure the trip driver is approved and owns the active vehicle, lock assignment/status transitions server-side, and restrict each driver to parcels linked to their own trip. Do not add a free-form `driver_id` update from the app.
- Current taxi OTP Edge Function is a useful server-side pattern (authenticated session, assigned-driver check, hashed OTP, expiry, resend cooldown, attempt limit, Twilio secrets stored server-side). It is explicitly bound to `public.bookings` and `taxi_ride_start_otps`, so it cannot be reused for Parcel merely by changing the UI; Parcel needs separate pickup and delivery OTP records and recipient verification logic.
- No live schema, production data, Edge Function or payment setting was modified during this review.

### v275 planning gate — Parcel + Payment (8 Dec 2026)
- Re-opened the exact current source `taxi-ride-otp/index.ts`, `src/services/backend.js`, v253 draft migrations, and live Parcel RPC definitions.
- Confirmed taxi OTP uses authenticated session, assigned-driver validation, hash-only storage, five-minute expiry, 60-second resend cooldown and five-attempt limit; it is taxi-specific and cannot be reused unchanged for Parcel.
- Confirmed `admin_mark_parcel_delivered` is Admin-only and requires a private proof object; it only transitions `in_transit` to `delivered`. It does not implement Driver pickup/delivery OTP or recipient signature.
- Wrote `PARCEL_PAYMENT_IMPLEMENTATION_PLAN_V275_HI.md` with the required secure sequence and test matrix. This is a plan, not implemented functionality.
- No source runtime code, live database schema/data, Edge Function deployment, gateway settings, ZIP or APK was changed/created in this step.


## v276 follow-up audit — 8 Dec 2026
- Parcel source `App.js` confirms sender/receiver mobile fields are stored inside `parcel_details`; booking creation still does not assign a Driver.
- Taxi OTP Edge Function is a useful reference only; it is bound to Taxi bookings and cannot be reused as Parcel OTP without a separate Parcel state machine/schema.
- Admin parcel status RPCs must not be used as Driver actions. Driver accept/reject and pickup/delivery verification require dedicated server-authorized functions and RLS.
- No app workflow, production DB, Edge Function deployment, payment gateway or APK changed in this audit pass.

## v276 Parcel Driver workflow audit — 8 Dec 2026
- Confirmed customer selects future `shared_taxi_trips` and booking stores `shared_trip_id`; no client-supplied driver assignment is stored.
- Confirmed Admin state machine is separate: pending -> quoted -> accepted -> picked_up -> in_transit -> delivered; Admin photo-proof RPC handles final transition.
- Live `parcel_bookings` RLS has customer own insert/read and Admin read only; no Driver Parcel policy found.
- Live Admin parcel RPCs are SECURITY DEFINER and EXECUTE is granted to authenticated; inspected functions enforce Admin permission internally.
- Added `PARCEL_DRIVER_WORKFLOW_AUDIT_V276_HI.md`. This is an audit document, not an implementation.
- No production changes, ZIP or APK created.

## v275 remaining-items verification — 8 Dec 2026
- Re-inspected `package.json` and `package-lock.json`: no native date/time picker package is installed or locked; no `node_modules` directory is available.
- Attempted npm registry metadata lookup for `@react-native-community/datetimepicker`; it failed with `EAI_AGAIN` (network/DNS unavailable). Therefore native picker dependency cannot be safely pinned/locked or built in this environment.
- RC intake currently supports Camera/Gallery image selection and explicitly states native OCR is unavailable. No ML Kit OCR package/plugin is installed; no offline OCR result should be claimed.
- Taxi ride-start OTP Edge Function exists and checks assigned `driver_id`, OTP hash, 5-minute expiry, resend cooldown and attempt limit. It depends on Twilio secrets; actual SMS delivery remains unverified. It is Taxi-specific, not Parcel OTP.
- `app.json` still has Google Maps native map setup and Expo Location background permissions. Source presence does not prove API-key billing, Android permissions, real GPS, background tracking or two-device customer visibility.
- No package versions/lockfile were fabricated, no native OCR fallback was represented as real OCR, and no release build or physical-device test was claimed.

## v277 continuation check — 8 Dec 2026
- Re-ran `node --check App.js`: PASS.
- Re-ran `node --check src/services/backend.js`: PASS.
- Parsed `app.json` and `package.json`: package ID remains `com.devboomisafar.app`, Android versionCode remains 274, Expo SDK `~56.0.24`, React Native `0.85.3`.
- Confirmed `react-native-maps`, `expo-location`, and `expo-image-picker` are declared.
- Confirmed `@react-native-community/datetimepicker` is not declared and no ML Kit / OCR dependency is declared.
- Confirmed there is no checked-in `android/` or `ios/` native project in this Expo-managed source snapshot.
- Tried resolving the native DateTimePicker package through npm; registry request failed with `EAI_AGAIN` (DNS/network unavailable). No dependency or lockfile was changed.
- Existing Taxi OTP Edge Function is Taxi-booking-specific; SMS requires Twilio secrets configured in Supabase. Real SMS delivery has not been verified.
- Existing Maps/Location source packages are present, but Android API key/billing and physical-device location/route/background tests remain unverified.
- RC workflow still has Admin approval/capacity gate; no native offline ML Kit OCR integration is present.
- No Expo dependency install, prebuild, Android release build, APK, production database change, or device E2E test was performed in this pass.

## v278 safe source correction — 8 Dec 2026
- Updated Taxi fare-preview and Taxi booking-submit date/time parsing to use the existing strict `parseLocalTravelDateTime()` validator, which accepts `YYYY-MM-DD` and `DD-MM-YYYY`, validates real calendar dates, and normalizes 24-hour or AM/PM time input.
- Incremented Android `versionCode` from 274 to 275; package ID remains `com.devboomisafar.app`.
- `node --check App.js` and `node --check src/services/backend.js` pass; `app.json` parses successfully.
- This does not add a native calendar/time picker; that dependency remains blocked by npm DNS `EAI_AGAIN`. ML Kit OCR, real SMS delivery, Android Maps/GPS device testing, Driver live-location two-device test, and full booking E2E tests remain pending.

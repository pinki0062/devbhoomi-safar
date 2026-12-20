# Devbhoomi Safar — Master Delivery Checklist

Last audited: 17 Dec 2026
Repository: pinki0062/devbhoomi-safar (main)
Supabase project: azxlgjqxhncamdykdzjn

This is a living verification record. “Source found” does not mean feature complete. A feature is PASS only after source validation, backend/security validation, Android build validation, and applicable real-device end-to-end testing.

## Priority 1 — user-approved major changes

| Item | Current evidence | Status | Required completion evidence |
|---|---|---|---|
| NaCaller missed-call verification for first registration/login | Supabase Edge Function `nacaller-phone-verification` ACTIVE v5, verify_jwt=false. Server checks rate limits and verification status. `consume` marks challenge used but returns no Supabase Auth session. App login still calls Supabase SMS `signInWithOtp` and `verifyOtp`. | BLOCKED — auth-session bridge not implemented | Safe Supabase Auth session issuance without weak/random passwords; preserve SMS fallback; test first registration, repeat login, expiry, replay, rate limits, and provider failure without burning a verified challenge. |
| Customer–Driver in-app voice calling + caller DP | Existing `hotel_booking_calls` and `hotel_booking_call_signals` tables and backend signaling helpers exist for hotel booking only. Source comment explicitly says media transport (WebRTC) is a separate native layer. No WebRTC dependency, `RTCPeerConnection`, media UI, incoming-call screen, or caller avatar binding found in App.js/package.json. | NOT IMPLEMENTED for Customer–Driver | Select/implement supported native audio transport; authenticated call authorization scoped to active booking and its two participants; incoming-call UI, accept/reject/end, permission handling, network failure handling, caller name/photo; test on two physical Android devices. |
| Char Dham travel module | Tourism seed JSON has four Char Dham entries (Gangotri, Yamunotri, Kedarnath, Badrinath), all draft and without verified coordinates/road/seasonal data. Live Supabase: tourism_destinations 1 total/1 published, 0 Char Dham rows; tour_packages 4 active/approved. Existing approved Char Dham package is still priced per adult/child (₹25,000/₹12,500), which conflicts with the user's newer whole-vehicle pricing rule. Required options: 4 Dham ₹40,000, 2 Dham ₹25,000, 1 Dham ₹15,000 per vehicle; Admin can adjust rates; booking goes to Admin, who assigns any eligible taxi driver. Carry forward the earlier 10-day route: Haridwar→Barkot; Barkot→Yamunotri; Barkot→Uttarkashi; Gangotri Darshan; Uttarkashi→Guptkashi; Kedarnath Yatra; return Guptkashi; Guptkashi→Badrinath; Badrinath Darshan/Joshimath; return Haridwar. | INCOMPLETE — audit found a bug in the existing booking date validator (regex matched a literal `\\d` rather than digits); fixed in App.js commit `a2d42a27557c953a7b153b6d3b54875a13edbc64`. Not yet built/tested. | Build a dedicated Char Dham journey/package flow using verified content, route/itinerary, package details, vehicle/hotel enquiry or booking links, season/registration/advisory notices; publish only verified destination data; test customer and admin workflows. |

## Build / release gate
- Build #101 (run 50104548261): native release APK build PASS; APK identity/integrity PASS for package `com.devbhoomisafar.app`, versionCode 373; emulator install and launch PASS. The app process (PID 2956) remained alive after 25 seconds, and `MainActivity` was resumed/visible with `launchFailed=false`; no app-process FATAL EXCEPTION/Fatal signal was detected in captured startup logcat. APK artifact ID 17142385345 (56,365,354 bytes; SHA-256 `618c9be5c8cd9521ecd5bcb438f01d7701f4237317bbc608e689a2d7579befd5`). This is a test APK, not final; physical-device test remains pending.
- Never release until emulator and physical-device checks pass and all mandatory checklist rows are PASS.
- Preserve existing Google Maps implementation and app identity; do not change package ID without a deliberate migration/signature compatibility plan.

## Broader project audit queue
- Admin service ON/OFF reflected immediately on customer Home and booking submission.
- Customer taxi booking; Local/Outstation/Sharing; fares, seat cutoff, max stops, home pickup and cancellation.
- Driver OTP, registration, documents/OCR, approval, online state, live location and subscription restrictions.
- Hotel owner onboarding, room inventory, booking, check-in OTP and in-app call.
- Parcel booking, driver OTP, delivery proof/photo/signature.
- Tour packages, tourism explorer and admin/operator publishing.
- Ads Studio, poster/image/text placements, 20-second rotation and blue strip.
- Google Maps key/billing, Places/Routes, route line and live GPS on Android.
- Payment provider checkout, webhook and reconciliation.
- SOS/112 warning, complaints, ratings, notifications and audit logs.
- Security: RLS, RPC grants, role boundaries, booking authorization, rate limits and secret handling.
- Android install compatibility, signature, package/version, startup/crash logs and two-device end-to-end tests.

## Evidence discipline
- Code present ≠ feature complete.
- SQL migration present ≠ migration deployed.
- Edge Function ACTIVE ≠ provider credentials/test successful.
- APK build/integrity PASS ≠ emulator launch PASS ≠ physical-device PASS.
- Do not consume scarce NaCaller credits or repeat the user's limited live test without a specific reason and consent.


## 20 Dec 2026 — Combined panel and live-backend audit (NOT release-ready)

Audited source branch: `feat/driver-district-eligibility-v403`; latest audited source commit: `1dd8e3c5a4bae19904dfc6c17682bf09a90eef7d`.

### Driver / Local Taxi
- District selector, 13-district labels, GPS district validation, sequential 30-second Local Taxi dispatch and Driver/Admin offer statistics are present in source.
- Live Supabase does **not** yet contain `driver_profiles.selected_districts`, `driver_live_presence.district`, `taxi_local_dispatch_sessions`, or `taxi_local_dispatch_attempts`.
- The following required live RPCs are absent: `driver_get_my_local_taxi_dispatch_stats`, `driver_get_my_local_taxi_offer_details`, `driver_list_available_districts`, `driver_pass_taxi_booking`, `driver_set_my_districts`, and `admin_list_local_taxi_dispatch_stats`.
- Source migration files exist, but are not applied to Live Supabase. The `driver-gps-district` Edge Function is not in the current Live Edge Function list; Google Maps secret/configuration and real GPS tests are unverified.
- Status: SOURCE PRESENT; LIVE BACKEND AND END-TO-END TEST BLOCKED.

### Hotel Owner
- Live database contains core hotel, room, inventory, hotel document/image and booking tables. This alone does not prove the full owner registration, upload, availability, booking and support flows pass.
- The approved PDF `Devbhoomi_Safar_Partner_Rules_Manual_Final_Order_Corrected.pdf` was not found in the current repository branch or accessible Library search. The final registration-only open/download link cannot be verified or completed without the exact approved PDF bytes.
- Status: CORE BACKEND PRESENT; FULL OWNER FLOW AND APPROVED RULES PDF INTEGRATION NOT VERIFIED.

### Admin
- Live platform service settings exist (7 rows); source includes service controls and a Dispatch Statistics screen.
- The Live RPC `admin_list_local_taxi_dispatch_stats` is absent, so the Dispatch Statistics screen cannot be treated as live-tested.
- Live Security Money settings are OFF and all Driver/Hotel Owner/Vehicle Owner amounts are zero. The read and Owner-only setter RPCs exist, but the current source panel only reads the settings; the requested Admin toggle UI is not wired in this branch.
- `admin_owner_set_service_area_boundary` and `service_areas.boundary_geojson` are absent in Live. The source polygon migration must not be applied until its fail-closed effect on multi-stop bookings and the need for verified polygons for all affected service areas are reviewed.
- Status: CORE ADMIN SCREENS PRESENT; SPECIFIC BACKEND AND SETTINGS GAPS REMAIN.

### OTP / Payments / Release controls
- Current branch App.js still imports and uses Supabase SMS `requestOtp` / `verifyOtp`; the NaCaller Missed Call login flow is not integrated into the current App.js.
- Live NaCaller Edge Function v9 still contains a Voice OTP action. Branch source commit `e999c7e3015387daf46860fd79ef93db1e47d48f` now rejects new Voice OTP start/check/consume paths, but this source change has **not** been deployed. Keep production deployment blocked until the supported Supabase Auth session handoff, NaCaller credentials, abuse controls and end-to-end tests are proven and the user approves.
- `PAYMENT_FEATURES_ENABLED` remains false. Source commit `1dd8e3c5a4bae19904dfc6c17682bf09a90eef7d` guards the disabled subscription RPC reads/actions so Driver entry and Admin approval do not depend on the unavailable subscription-fee RPCs in the no-payment test build.
- The migration folder still contains duplicate historical version prefixes (including legacy 8-digit prefixes). One new 14-digit duplicate was fixed by renaming the Char Dham service-switch migration to `20261220101000`; remaining duplicate migration versions and historical files require reconciliation before any migration push.
- Current source `app.json` and the v373 APK workflow still hard-code Android versionCode 373. Reconcile the prior v374 test artifact history and increment the version before the next consolidated APK.
- No new APK was built in this audit. No Live database migration or Edge Function deployment was performed.

### Release gate
Do not mark any panel complete until its source, RPC/schema/RLS, Android build, emulator launch and applicable real-device workflows pass. Do not enable payment collection in the consolidated Testing APK.

## 20 Dec 2026 — Live Driver District / Dispatch rollout (database applied; E2E pending)

- User explicitly approved applying the Driver/Dispatch backend changes to Live Production Supabase and confirmed that `GOOGLE_MAPS_API_KEY` is configured in Edge Function Secrets.
- Applied these four migrations successfully, in dependency order:
  - `20261220094036` — `driver_live_gps_verified_district_v401`
  - `20261220094041` — `local_taxi_sequential_30s_dispatch_v402`
  - `20261220094050` — `local_taxi_dispatch_stats_v403`
  - `20261220094056` — `driver_district_selection_eligibility_v403`
- The v402 migration was updated in the feature branch before applying: removed the active subscription-row requirement from Local Taxi candidate selection and acceptance because launch subscriptions are disabled and Live `driver_subscriptions` has zero rows. The 30-second offer, Pass and Timeout records, nearest-GPS-first order and accepted-count tie-breaker remain in place.
- Deployed Edge Function `driver-gps-district` ACTIVE v1 with JWT verification enabled. Function source authenticates the signed-in Driver, requires Approved + Online status, checks GPS accuracy, verifies the Google result is in Uttarakhand/India, maps the district against Service Areas, and stores verified district coordinates.
- Post-deployment SQL verification PASS: `driver_profiles.selected_districts` exists; all four GPS district columns exist; both dispatch tables exist; all 9 expected Driver/Dispatch RPCs exist; the expiry cron job exists; 13 active districts remain available; Online and Sharing eligibility check selected districts; Local Taxi acceptance checks fresh verified GPS district; the subscription-row acceptance gate is absent.
- RPC permission checks PASS: district list/save and Driver Pass are available to authenticated users but not anon; internal dispatch advance is not executable by anon or authenticated roles.
- Supabase project critical issues query returned no critical findings. Existing warning-level advisor findings remain and are not represented as newly introduced or cleared by this rollout.
- Important E2E limitation: Live database currently has 1 Driver profile and 0 Approved Drivers. Therefore a real signed-in Approved Driver GPS / Local Taxi offer / Pass / Timeout / Sharing publish test could not be performed. No test Driver, booking or dispatch records were created.
- No NaCaller function was deployed or enabled; payment remains disabled; no APK was built.
- Status: LIVE DB MIGRATIONS APPLIED; GPS EDGE FUNCTION DEPLOYED; STATIC/SCHEMA/ACL CHECKS PASS; REAL DRIVER END-TO-END AND ANDROID TESTING PENDING.

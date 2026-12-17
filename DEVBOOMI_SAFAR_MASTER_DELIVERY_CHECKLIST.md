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

# Devbhoomi Safar v271 — Consolidated Source Audit / Fix Report

## Applied in this pass
- Removed the redundant second Local/Personal Taxi vehicle selector. The primary selector remains in the pickup/drop section.
- Removed the registration-time Security Deposit warning UI, because the product decision is to use subscriptions instead of security deposits. Legacy database/API code is intentionally retained; it must be migrated and verified before deleting it.
- Set Android `versionCode` to 271.
- Preserved existing source files and app modules; no feature folders were deleted.

## Verified from source archive
- `package.json`, `package-lock.json`, `app.json`, and `eas.json` are present.
- Android package ID is `com.devboomisafar.app`.
- Google Maps dependency `react-native-maps` and Expo location dependency are present.
- Driver subscription UI and admin payment review UI are present.
- Admin vehicle review requires RC-based passenger capacity confirmation.

## Pending — not claimed as fixed or tested
- Sharing Taxi Edge Function non-2xx failure: requires live Supabase function/log and authenticated request testing.
- Seat inventory atomicity / concurrent booking and cutoff fare recalculation: requires backend SQL/function review and live concurrency test.
- OTP delivery and verification: requires configured provider secrets and real device test.
- Google Maps billing/API key, route line, GPS accuracy: requires Android device test with production key and billing enabled.
- Home Pickup acceptance, advance collection, ₹12/km/person round-trip charge: requires complete customer-driver-admin E2E test.
- Native offline ML Kit RC OCR is not installed/implemented; current Admin manual RC capacity verification remains.
- Parcel delivery OTP, proof photo/signature and in-app call: source/backend/device verification pending.
- Hotel booking, room inventory, payments, notifications and tour packages: E2E testing pending.
- Hidden Admin entry, role/RLS boundaries, subscription expiry and driver ride acceptance restrictions: security test pending.
- Hindi/English layout, keyboard auto-scroll, date/time picker and future-date validation: Android UI test pending.
- Build/APK signing, installability, package ID and versionCode verification: pending a fresh Android build.

## Important
This is a source-level consolidated pass, not a claim that all product checklist items are complete. Do not mark any pending item Done until its specified test passes.

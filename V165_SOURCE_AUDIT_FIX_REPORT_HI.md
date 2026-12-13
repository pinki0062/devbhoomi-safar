# Devbhoomi Safar — v165 Source Audit & Fix Report

तारीख: 02 दिसंबर 2026

## आधार
- Input archive: `Devbhoomi-Safar-Expanded-Integration-v164-Google-Maps-Deployed(2).zip`
- Existing project structure and features preserved.
- This archive contains the original v164 project plus the single source correction described below and this report.

## v164 verification
- ZIP archive integrity: PASS.
- Root `App.js`, `index.js`, `src/services/backend.js`, `src/services/supabase.js`, and `src/services/maps.js` were inspected.
- TypeScript transpile/parser diagnostics (JSX enabled): PASS for all five source files.
- Node syntax check: PASS for `index.js` and all root JS service files.
- App.js imports: all 142 imported backend service exports were found.
- Android package remains `com.devboomisafar.app`.
- EAS preview profile remains internal APK; production profile remains AAB.
- No package lockfile is included. No fabricated lockfile was added.

## Confirmed source bug fixed in v165
In `src/services/backend.js`, `uploadMyTourOperatorDocument()` queried a Tour Operator profile with only `user_id,verification_status`, then used `profile.id` as `operator_profile_id` when inserting the document row. Since `id` was not selected, the upload insert could receive an undefined profile ID and fail.

Correction:
- The profile lookup now selects `id,user_id,verification_status`.
- The existing ownership check, storage path, file type/size validation, upload and rollback behavior are otherwise unchanged.

## Live Supabase observations (read-only)
- Project status: `ACTIVE_HEALTHY`.
- Database version: PostgreSQL 17.
- Applied migration history returned 147 entries.
- ZIP root `supabase/migrations/` contains 80 SQL files; archived `v18work/` contains 6 older SQL files.
- The v153, v155 and v157 SQL files are present in the ZIP.
- Live `admin_set_tour_operator_status`, `admin_update_parcel_booking`, and `admin_update_complaint_status` definitions include the corresponding workflow guards and permission checks; their authenticated EXECUTE is enabled and anon EXECUTE is disabled.
- Hotel booking create/cancel and owner inventory RPCs exist. Their bodies were inspected read-only; no test bookings or inventory changes were made.
- `google-maps-proxy` is ACTIVE, version 5, `verify_jwt=true`.
- Live Security Advisor still reports 2 anon-executable SECURITY DEFINER read functions, 102 authenticated SECURITY DEFINER functions, 22 multiple-permissive-policy findings, and leaked-password protection disabled. These are not blanket-revoked because they need per-function and app-flow analysis.
- Current live data counts observed: hotels 1, hotel_rooms 1, room_inventory 30, hotel_booking_groups 0, hotel_booking_items 0, tour_operator_profiles 0, tour_operator_documents 0, payment_transactions 0, audit_logs 1.

## Not changed
- No live database migrations or DDL were applied.
- No database records, bookings, inventory, payments, or user profiles were modified.
- No Supabase secrets were read or changed.
- No Edge Function was redeployed.
- No Expo account linking or APK build was attempted.
- No credentials or service-role keys were added to the app.

## Still blocked / requires account or external setup
1. Confirm `GOOGLE_MAPS_API_KEY` and `SUPABASE_SERVICE_ROLE_KEY` are configured in Supabase Edge Function secrets, without exposing their values.
2. Confirm Google Places API (New), Routes API, billing and server-key restrictions in Google Cloud.
3. Review and resolve Security Advisor findings function-by-function; avoid blanket EXECUTE revokes.
4. Resolve the 147-live vs 80-archive migration history gap by reconciling each migration before any replay or restore.
5. Generate a reproducible lockfile in a network-enabled npm environment.
6. Link the user's existing Expo/EAS project and obtain its real project ID.
7. Run authenticated device end-to-end tests for OTP, hotel, admin, taxi, sharing, tour operator, parcel, notifications, maps and payments.
8. Build the Android APK only after the above work is complete, as requested.

## APK status
NOT BUILT — intentionally deferred until all other work is complete.

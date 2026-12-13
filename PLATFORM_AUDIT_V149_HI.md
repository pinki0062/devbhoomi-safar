# Devbhoomi Safar — Platform Audit v149

तारीख: 01 December 2026

## Source checks
- Existing Expo React Native project retained; Android package `com.devboomisafar.app`.
- `src/services/backend.js` includes customer taxi, driver, vehicle, hotel, hotel photo/document, admin, support chat, tour operator, parcel, notifications, and service-area functions.
- Taxi booking client invokes the `google-maps-proxy` Edge Function using `action: create_taxi_booking`; fare preview uses `quote_taxi_fare_for_pickup` RPC.
- Hotel Owner inventory calendar fix from v147 is present and validates strict calendar dates; query uses inclusive start and exclusive end.
- Existing docs in the archive include historical reports. Where their counts conflict with live read-only audit, use the v149 correction report.

## Live Supabase read-only status
- Active service areas: 91; terrain configured 91/91 (71 Hilly, 20 Plain).
- Hilly driving windows: 0/71 configured; actual local windows must be supplied, not guessed.
- Fare rules: 0 total, 0 active.
- Approved drivers: 0; active vehicles: 0.
- Approved hotels: 0.
- Hotel booking groups: no records observed in earlier audit.
- Hotel hold expiry cron: active every minute.
- `owner_update_room_inventory(uuid,date,integer,numeric)` execute: authenticated=true, anon=false, public=false.

## Explicitly not done
- No Customer/Owner E2E booking tests, no real booking rows created.
- No live fare/time-window values guessed or inserted.
- No payment gateway, refund, settlement or payout-provider integration; deferred by user.
- Expo Snack direct publish not available through current tools.
- GitHub branch remains a partial source import; the v149 report is a status artifact, not a claim of complete source sync.
- EAS build was not run; `expo.extra.eas.projectId` is absent and Expo account linking/build access is needed.

## Current blockers before non-payment launch readiness
1. Configure 71 hilly-area operating windows using confirmed local rules.
2. Add Admin-approved fare rules for required vehicle/terrain combinations.
3. Complete real driver/vehicle onboarding, document checks, service-area assignment and approvals.
4. Complete hotel owner verification, room inventory and photo/document approvals.
5. Verify Google Maps Edge Function secrets/deployment and runtime response.
6. Complete Android EAS build, install validation, and eventual user-requested final E2E pass.

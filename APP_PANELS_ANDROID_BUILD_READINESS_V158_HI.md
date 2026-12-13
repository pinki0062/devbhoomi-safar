# Devbhoomi Safar – Customer, Driver, Hotel Owner Integration Review & Android Build Readiness v158

तारीख: 01 दिसंबर 2026  
आधार: v157 full source ZIP, static source inspection, live Supabase read-only checks

## Customer Panel – verified in source
- Taxi booking UI requires pickup/drop/date/time, vehicle and Google Routes provider; server fare quote uses `quote_taxi_fare_for_pickup`; booking creation is routed through `google-maps-proxy` action `create_taxi_booking` rather than trusting a client fare.
- Hotel booking uses the existing multi-room `create_hotel_booking` RPC; app does not directly decrement inventory. Customer cancellation uses `cancel_hotel_booking`.
- Tour booking calls `create_tour_booking`; live function definition checks package active and `approval_status='approved'`.
- Parcel and complaint creation are connected to Supabase. Parcel customer creation policy constrains customer ownership, pending status and null quote.
- Customer booking history combines taxi, sharing, hotel, tour and parcel records.

## Driver Panel – verified in source/live RPC definitions
- Registration creates pending profile; vehicle starts inactive and pending.
- Driver document upload supports PDF/JPG/PNG/WEBP, max 10 MB, private bucket; Admin document review RPC exists.
- Online state is server RPC `driver_set_online`; function contains authentication, approval, active vehicle/service-area guards.
- Open taxi booking list checks approval, online and service-area conditions. Accept RPC locks booking row and checks driver approval/online/area before assignment.
- Ride status RPC permits accepted → driver_arriving → ongoing → completed and locks the assigned booking.
- Background location task checks active-share RPC before uploading location; Google Maps API key is proxied server-side, not embedded in the app.

## Hotel Owner Panel – verified in source/live storage
- Hotel registration starts pending. Owner rooms/photos/documents/availability and owner booking list are connected.
- Room inventory changes use `owner_update_room_inventory`, which checks owner identity, locks inventory and prevents reducing below reserved rooms.
- Hotel bookings use transactional multi-room inventory hold RPC; Owner confirm/reject use separate locked RPCs and payment-state rules.
- Owner photos/documents use private Storage buckets and Admin review. Current buckets hotel-images, hotel-documents, driver-documents, hotel-chat-private are private with 10 MB limits and MIME allowlists.

## Important limitations / follow-up
1. No authenticated device E2E run (as user requested no testing until app completion).
2. Google Maps Edge Function secrets/runtime route verification not tested in this source review.
3. Payment gateway intentionally not connected; remains later phase.
4. Customer-facing multi-room booking, partner uploads and live location still need full device walkthrough before launch.
5. Supabase Security Advisor: two anonymous SECURITY DEFINER RPCs are exposed: `get_active_advertisements()` (returns only active approved ad fields) and `get_platform_service_settings()` (returns service keys/enabled/customer messages). This appears intentional for public app configuration, but keep output fields non-sensitive. Five RLS-enabled tables have no direct policies: partner_security_settings, payment_gateway_settings, payment_transactions, platform_service_settings, taxi_driver_locations; direct table access is therefore unavailable and expected app paths use guarded RPCs. Recheck after any future Data API exposure change.

## Android build readiness
- Android package ID is `com.devboomisafar.app`.
- `eas.json` already has `preview` internal APK profile and `production` AAB profile.
- `app.json` contains Android adaptive icons and location permissions/plugin configuration.
- Expo SDK dependency currently declared `expo ~56.0.24`; source includes React Native 0.85.3.
- `extra.eas.projectId` is missing from app.json; this project is not linked to an EAS project in this archive. Do not invent a project ID. EAS build cannot be run until the existing Expo account/project is linked (`eas init`/EAS project selection) and the generated projectId is added.
- No package lockfile is present. Before a reproducible cloud build, install dependencies with the intended package manager and commit its lockfile.
- Build profiles are prepared, but no APK was generated and no EAS build was submitted.

## Static verification
- `node --check src/services/backend.js`, `src/services/supabase.js`, `index.js`: passed.
- TypeScript compiler parser check `tsc --allowJs --checkJs false --jsx react --noEmit --noResolve --skipLibCheck --target ES2022 App.js`: exit 0 (syntax parse only; not a full Expo type/build validation).
- app.json and eas.json parse as JSON.
- ZIP integrity checked after report append.

No live user, booking, payment, hotel, driver or inventory records were created or modified. This review made no live database changes.

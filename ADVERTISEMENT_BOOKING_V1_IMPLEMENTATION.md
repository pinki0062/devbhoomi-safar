# Advertisement Booking v1 — isolated implementation

This feature is intentionally developed on `feature/advertisement-booking-v1`.
No existing application source file has been edited: `App.js`, `src/services/backend.js`,
the existing Home screen, taxi modules, Admin ad manager, and current APK workflow remain untouched.

## Included in this branch
- `src/advertisements/AdvertisementBookingScreen.js`: standalone advertiser booking UI for partner text ticker and poster/video formats.
- `src/advertisements/service.js`: reads Admin-configured fixed packages, uploads advertiser media, creates campaigns, and lists the advertiser's campaigns.
- `src/advertisements/adminService.js`: Admin wrappers for listing campaigns, setting a fixed price by format and duration, setting GST, and reviewing campaigns.
- `supabase/migrations/20261215000100_advertisement_booking_v1.sql`: campaign/payment-event schema, RLS policies and campaign review RPC.
- `supabase/migrations/20261215000200_advertisement_fixed_packages_zero_price_gst.sql`: fixed duration package rates, automatic GST, ₹0 package support, media metadata, and API grants.

## Locked placement rules
- The upper blue ticker remains exclusively platform-owned (Devbhoomi Safar Admin).
- Partner text campaigns use only `partner_ticker` (the lower blue ticker).
- Partner poster/video campaigns use only `poster`.
- Advertisers cannot select or change placement.
- Campaigns are inactive and pending by default. Admin approval is required.

## Pricing and payment rules
- Admin sets one fixed package price and GST percentage for each format + duration.
- The customer sees package price, calculated GST and total; the mobile client does not set the price.
- A zero-price package is recorded as `waived`, not falsely as a captured gateway payment. It still requires Admin approval.
- Paid packages remain `unpaid` until a verified payment webhook changes their status. Paid checkout and signed Razorpay/Cashfree webhook are not implemented in this branch.

## Remaining integration gates
1. Admin package-rate and campaign-review wrappers are present, but the corresponding screens/actions are not yet wired into the existing Admin Panel.
2. The advertiser booking screen is standalone and not wired into app navigation. This is deliberate to keep all existing app code locked.
3. The new SQL migrations are source-only and have NOT been applied to the live Supabase project. They must be reviewed and applied through a controlled migration, then verified with RLS/security tests.
4. Paid checkout and signed gateway webhook are not implemented. Do not allow a mobile client to mark a paid campaign as paid.
5. End-to-end tests are still required for text ticker, poster image/video, campaign approval, expiry, and the public feed.

## Verification notes
- Branch base: `da05b4902d16c4e25aee85d64b377dd4449de118`.
- The branch is additive; no tracked files on `main` have been edited by this work.
- Live Supabase was inspected read-only for the existing `ads`, `advertisement_media`, storage bucket, and RLS structures. The new campaign tables do not exist in the live project yet.
- Existing `advertisement-images` bucket supports a 50 MiB file limit and image/video MIME types.
- No APK has been built from this feature branch.

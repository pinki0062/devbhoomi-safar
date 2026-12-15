# Advertisement Booking v1 — isolated implementation

This feature is intentionally developed on `feature/advertisement-booking-v1`.
No existing application source file has been edited: `App.js`, `src/services/backend.js`,
the existing Home screen, taxi modules, Admin ad manager, and current APK workflow remain untouched.

## Included in this branch
- `src/advertisements/AdvertisementBookingScreen.js`: standalone advertiser booking UI for partner text ticker and poster/video formats.
- `src/advertisements/service.js`: reads Admin-configured packages, uploads advertiser media, creates a campaign, and lists the advertiser's campaigns.
- `src/advertisements/adminService.js`: Admin RPC wrappers for campaign review and pricing configuration.
- `supabase/migrations/20261215000100_advertisement_booking_v1.sql`: additive campaign/pricing/payment-event schema, RLS policies and RPCs. The migration is source-only and has NOT been applied to the live Supabase project.

## Locked placement rules
- The upper blue ticker remains exclusively platform-owned (Devbhoomi Safar Admin).
- Partner text campaigns use only `partner_ticker` (the lower blue ticker).
- Partner poster/video campaigns use only `poster`.
- Advertisers cannot select or change placement.
- Campaigns are inactive and pending by default. Admin approval is required after payment verification.

## Important remaining integration gates
1. Payment gateway checkout and a signed Razorpay/Cashfree webhook are not implemented in this isolated feature. The UI deliberately saves campaigns as unpaid and warns that they cannot go live. Never set `payment_status='paid'` from the mobile client.
2. Poster media must be linked into the existing `advertisement_media` feed with validated MIME/file metadata before the poster can be treated as fully integrated. This branch currently stores the media path on the campaign; the existing ad feed integration still needs a reviewed final mapping.
3. Admin UI screens for editing package prices and reviewing advertiser campaigns need to be added to the existing Admin panel in a later integration change. Admin RPC wrappers and database functions are included.
4. The migration must be reviewed against live Supabase schema/policies, applied through a controlled migration, and verified with RLS/security tests before app integration.
5. The standalone screen is not yet wired into app navigation. This is deliberate to keep all existing app code locked.

## Verification
- The branch was created from main commit `da05b4902d16c4e25aee85d64b377dd4449de118`.
- Main branch files have not been changed by this feature branch.
- No APK has been built from this feature branch.

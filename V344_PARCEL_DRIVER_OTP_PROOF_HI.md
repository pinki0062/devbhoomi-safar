# Devbhoomi Safar v344 — Parcel Driver OTP & Proof Workflow

## Implemented in source and deployed backend
- Driver panel now includes Parcel Deliveries for parcels linked to the driver's own Sharing Trip.
- Server RPC restricts the list to the assigned driver, Admin-approved driver profile, Admin-approved active vehicle, and scheduled/started trip.
- Sender pickup OTP and receiver delivery OTP are separate; each is 6 digits, valid for 5 minutes, one-use, 60-second resend cooldown, maximum 5 attempts.
- Pickup OTP atomically advances accepted -> picked_up. Driver action advances picked_up -> in_transit.
- Delivery OTP atomically advances in_transit -> delivered only when delivery photo and receiver signature photo exist in private storage.
- Private storage insert/read policies are scoped to the assigned driver, active in-transit parcel, and driver-owned folder.
- Parcel service switch is checked before customer navigation; service remains disabled by default.
- Taxi OTP atomic fix and Maps proxy authentication fix are preserved.

## Not yet verified
- Real Twilio send/receive and Android end-to-end flow (customer -> Admin quote/accept -> assigned driver -> sender pickup OTP -> transit -> receiver OTP -> proof upload -> Admin/customer review).
- Gallery permissions, uploads, storage policies, and live SMS require real device testing.
- No APK built. Do not enable Parcel publicly until end-to-end testing passes.

# Devbhoomi Safar v350 — Parcel Subscription + OTP Guard

- Admin Parcel menu is visible to Admin/Operator only with `booking_management` permission.
- Admin can quote, accept or cancel. Acceptance requires customer-selected scheduled trip, approved driver, active approved vehicle and a current Driver subscription (Admin exemption, valid trial or active paid period).
- Admin cannot move a Parcel to picked_up, in_transit or delivered. Those states require the assigned Driver's OTP workflow.
- Authenticated Admin execution of the legacy manual-delivery RPC is revoked. Customer/Admin proof viewing remains read-only.
- Driver Camera/Gallery capture, private proof and signature uploads, Sender Pickup OTP and Receiver Delivery OTP remain in the existing root app.
- Android package `com.devboomisafar.app`; versionCode 350.

## Pending device validation
No APK or Android runtime tests are claimed. Real Twilio SMS, Android camera/gallery, storage upload, OTP lifecycle and full customer-driver-admin E2E must pass before enabling Parcel service.

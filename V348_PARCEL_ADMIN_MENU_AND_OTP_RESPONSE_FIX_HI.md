# Devbhoomi Safar v348 — Parcel Admin Menu + OTP Response Guard

- Added Parcel Management to the Admin panel menu. Visibility remains governed by the existing `booking_management` permission.
- Added a Parcel list refresh action to the Admin Parcel Management screen.
- Driver Parcel workflow from v347 remains in the root Android app: assigned-trip parcel list, sender Pickup OTP, in-transit transition, receiver Delivery OTP, delivery proof photo and receiver signature photo from Camera/Gallery.
- Hardened the client so it checks the Edge Function response body before showing OTP sent/verified success. A returned error or missing success status is no longer treated as success.
- No new native dependency added. Android package remains `com.devboomisafar.app`; versionCode 348.

## Not passed / pending
- Android build and runtime tests not run here.
- Twilio real SMS, Camera/Gallery, private Storage upload, pickup/delivery status transition, customer/admin proof view and full E2E still require test accounts and a real Android device.
- Parcel service remains disabled until all end-to-end tests pass.

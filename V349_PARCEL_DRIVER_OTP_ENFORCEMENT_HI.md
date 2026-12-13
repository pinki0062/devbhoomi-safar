# Devbhoomi Safar v349 — Admin Status Guard

- Admin Parcel Management is exposed in the Admin menu and still requires `booking_management` permission.
- Admin may quote, accept (only when customer-selected trip has an approved driver and active approved vehicle), or cancel a parcel.
- Admin UI no longer offers manual `picked_up` or `in_transit` transitions or a manual delivery override.
- Database `admin_update_parcel_booking` rejects Admin pickup/transit/delivered transitions. Pickup and delivery completion must use the assigned driver's OTP workflow.
- `admin_mark_parcel_delivered` execute permission is revoked from authenticated users; the driver OTP workflow remains the normal delivery path.
- Existing Camera/Gallery photo and receiver signature flow retained. Android package `com.devboomisafar.app`, versionCode 349.

## Pending real-device verification
Twilio SMS, Camera/Gallery, Storage upload, OTP transitions, Customer/Admin proof visibility and complete E2E remain untested on a real Android device. Parcel service remains disabled until those tests pass.

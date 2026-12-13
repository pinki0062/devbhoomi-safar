# Devbhoomi Safar v345 — Parcel Driver Workflow

- Driver app screen for own assigned-trip parcels, pickup OTP, transit update, delivery OTP, delivery photo and receiver-signature photo.
- Server-side access is revalidated at every status transition: approved driver, assigned trip, scheduled/started trip, and approved active vehicle.
- Separate one-use sender pickup and receiver delivery OTPs; 5-minute expiry, 60-second resend cooldown, five attempts.
- Pickup and delivery state transitions occur atomically with OTP consumption.
- Delivery confirmation requires both proof files in the private parcel bucket.
- Storage upload/read policies are scoped to the assigned driver and in-transit parcel.
- Customer parcel navigation checks the Admin service switch; default remains disabled.

## Not passed / pending real-device tests
- Twilio SMS send/receive, actual driver/customer accounts, Android gallery permissions, upload, status transitions, customer/admin proof review, full end-to-end.
- No APK built. Parcel service must remain disabled until these tests pass.

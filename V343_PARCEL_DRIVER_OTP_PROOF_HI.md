# Devbhoomi Safar v343 — Parcel Driver Workflow Foundation

- Driver parcel list is restricted by assigned shared trip, approved driver, approved active vehicle, and trip status.
- Pickup and delivery OTP challenges are separate, 5-minute, one-use challenges with a 60-second resend cooldown and five-attempt limit.
- Pickup OTP confirmation changes parcel status to picked_up. Driver can then mark it in_transit.
- Delivery OTP requires delivery photo and receiver signature photo in private storage before delivered status is committed.
- Parcel OTP is sent through the deployed parcel-otp Edge Function; Twilio secrets are required.
- Customer parcel entry is hidden/blocked while Admin parcel service switch is disabled.

## Not yet verified
- Real Twilio SMS send/receive, Android UI behavior, camera/gallery permissions, proof upload and full driver/customer/admin E2E.
- Parcel service remains disabled by default. Do not enable for public production use until E2E tests pass.
- APK has not been built.

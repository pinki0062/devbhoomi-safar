# Devbhoomi Safar v347 — Parcel Proof Camera + Gallery

- Driver Parcel screen already present in v346 source; this update keeps its pickup OTP, transit, delivery OTP and private proof upload flow.
- Delivery proof photo and receiver signature proof can now be captured with the camera or selected from the gallery.
- No new native dependency added.
- Android package ID remains `com.devboomisafar.app`; Android versionCode is 347.

## Not passed / pending
- Camera/gallery permissions and photo capture must be tested on a real Android device.
- Twilio SMS send/receive, private upload, pickup/delivery status transitions, customer/admin proof viewing and full end-to-end tests remain pending.
- No APK built. Keep Parcel service disabled until those tests pass.

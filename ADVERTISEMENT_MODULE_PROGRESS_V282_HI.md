# Devbhoomi Safar v282 — Advertisement Module Progress

## Included in this source revision
- Keeps existing advertisement creation and admin approval workflow.
- Adds signed media URLs to the Admin Ads list as well as the approved customer feed.
- Customer Home now selects an uploaded image from the multi-media records, falling back to the legacy `ads.image_path` image.
- Non-image media records with signed URLs are shown as open links (video/audio/document); these open via the device's registered app/browser.
- Customer Home rotates advertisements every 20 seconds (4 ads = 80 seconds; 5 ads = 100 seconds).
- Android `versionCode` is 282; package remains `com.devboomisafar.app`.
- Existing MIME allowlist/signature checks and Supabase migration from v281 are retained.

## Not completed / not verified
- Creating up to four separate advertisements in one batch is not implemented.
- In-app video playback is not implemented; video files currently open externally.
- Animated GIF playback has not been verified on Android devices.
- Documents/audio external opening has not been verified on Android devices.
- Supabase migration has not been applied to the live project; Storage bucket MIME/size policy is therefore not confirmed live.
- No Android APK build or device end-to-end test was run. No claim is made that OTP, Maps, GPS, or other modules passed.

## Checks run
- `node --check App.js` passed.
- `node --check src/services/backend.js` passed.
- `app.json` and `package.json` JSON parsing passed.
- ZIP integrity is checked separately after archive creation.

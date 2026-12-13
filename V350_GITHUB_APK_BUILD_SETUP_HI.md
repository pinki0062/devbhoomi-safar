# v350 GitHub Source Preflight

- Source version: v350
- Android package: `com.devboomisafar.app`
- Android versionCode: `350`
- Workflow: `.github/workflows/v350-source-preflight.yml`
- APK build: deliberately disabled until the user-required Green Signal.

## What the workflow checks

1. Required source/config/lock files exist.
2. Android package ID and versionCode are exactly as required.
3. `npm ci --legacy-peer-deps` installs the locked dependencies.
4. Expo public config resolves.
5. App JSX and backend/maps JavaScript syntax validate.

The workflow stops after source preflight. It does not build or claim an APK. A separate APK workflow should only be enabled after live Android testing of Maps, OTP/SMS, GPS/location sharing, Parcel pickup/delivery OTP and proof upload, and the remaining end-to-end checks all pass.

## Repository note

The repository's previously inspected latest Actions diagnostic was based on an older v290 archive, not this v350 ZIP. Upload/commit this exact v350 source tree before running this preflight. Do not run the older repository source and call it a v350 result.

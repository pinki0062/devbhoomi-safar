# Devbhoomi Safar v232 — Android APK Build

- Source baseline: v231 Hotel Owner Menu Fix
- Android package: com.devbhoomisafar.app
- Android versionCode: 227 (incremented from 226 for a new install/update)
- EAS profile: preview (internal distribution, APK)
- Hotel Owner role/menu is present in App.js (`menu.hotel`) and the home role selector includes `hotel`.

## Build command (run from this project folder)

```bash
npm ci
npx eas-cli login
npx eas-cli build --platform android --profile preview
```

Do not share Expo passwords, OTPs, access tokens, or signing credentials in chat.

A successful build is not claimed by this source package. Download the APK only after EAS reports the build as Succeeded.

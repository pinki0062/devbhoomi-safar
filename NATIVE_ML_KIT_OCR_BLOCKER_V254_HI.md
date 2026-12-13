# Native ML Kit OCR Integration Blocker — v254

The project uses Expo SDK 56 / React Native 0.85.3 and already includes `expo-image-picker`.

The native OCR package could not be verified from the npm registry in this build environment (package metadata request timed out). No unverified package/version was added and no JavaScript-only OCR stub was introduced. A real integration must pin a compatible native package, update `package.json` and `package-lock.json` together, confirm Expo prebuild/autolinking compatibility, build a native Android APK, and test offline OCR on a physical device.

Until that work is complete, the app explicitly labels OCR as unavailable and uses Admin's manual RC verification path. Do not report OCR as implemented.

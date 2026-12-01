# Devbhoomi Safar – Android EAS Dependency Check v163

तारीख: 01 दिसंबर 2026

## v162 source से पुनः सत्यापित
- Expo name: Devbhoomi Safar; slug: devbhoomi-safar.
- Android package: com.devboomisafar.app; version 1.0.0; versionCode 1.
- EAS preview profile: internal distribution, Android APK.
- EAS production profile: Android App Bundle (AAB), autoIncrement true.
- app.json में extra.eas.projectId नहीं है.
- App icon, Android adaptive icon के चारों assets और favicon मौजूद हैं.
- Root package.json में Expo ~56.0.24, React 19.2.3, React Native 0.85.3 और Expo Location ~56.0.26 हैं.
- Root में package-lock.json/yarn.lock/pnpm-lock.yaml और node_modules मौजूद नहीं हैं.

## Lockfile generation
Command: npm install --package-lock-only --ignore-scripts --no-audit --no-fund --fetch-retries=1 --fetch-timeout=90000
- 120 सेकंड के execution limit पर timeout.
- कोई package-lock.json नहीं बना; हाथ से/अनुमान से lockfile नहीं जोड़ी.

## Build / Account linking
- इस session में EAS CLI/Expo account linking का उपलब्ध connector/tool नहीं मिला.
- वास्तविक EAS project ID verify नहीं कर सका; extra.eas.projectId में अनुमानित ID नहीं डाली.
- APK/AAB build execute नहीं हुआ.

## निष्कर्ष
Android build profiles और assets मौजूद हैं, लेकिन reproducible dependency install, EAS project linking और cloud build अभी blocked हैं. कोई DB, secret, booking, payment या user data change नहीं किया; कोई E2E booking test नहीं चला.
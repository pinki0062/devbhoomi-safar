# Taxi v224b Android APK build

This branch contains a dedicated EAS workflow for the verified Taxi-only v224b source.

## One-time setup
1. Upload `Devbhoomi-Safar-Taxi-Only-v224b-Source.zip` to the repository root on branch `taxi-v224b-build`. Keep the filename exact.
2. In GitHub repository Settings → Secrets and variables → Actions, add `EXPO_TOKEN` (Expo access token). Never put the token in source code or chat.
3. In the Expo project environment named `preview`, configure `GOOGLE_MAPS_ANDROID_API_KEY` as a secret. Use a restricted Android Maps SDK key with the correct package and SHA-1 restrictions, and ensure the required Google Maps billing/APIs are enabled.

## Run
Open Actions → “Devbhoomi Safar Taxi v224b Android APK” → Run workflow → branch `taxi-v224b-build`.

The workflow checks package ID `com.devbhoomisafar.app`, Android versionCode 224, EAS project ID, package lockfile, and dependency installation before starting an internal APK build.

A successful EAS submission is not a substitute for device testing. Verify installation/update, login, maps/autocomplete, Local Taxi, Outstation Personal, Sharing seat cutoff/fare calculation, ride-start SMS OTP, live driver location, and cancellation rules before calling the app production-ready.

# Devbhoomi Safar — Android APK Build (v144)

## Configuration completed
- App display name: Devbhoomi Safar
- Expo slug: devbhoomi-safar
- Android application ID: com.devbhoomisafar.app
- EAS preview profile creates an installable APK (`distribution: internal`, `buildType: apk`).
- Production profile is configured for Android App Bundle (AAB), not needed for the first phone test.

## Build from an Android phone
1. Upload/import this project into a GitHub repository or open it in a cloud development environment that supports a terminal. A normal GitHub file browser cannot run builds.
2. Open the project terminal. Install Node.js and EAS CLI if not already present: `npm install -g eas-cli`.
3. Install dependencies: `npm install`.
4. Sign in to Expo: `eas login`.
5. From the project root, run: `eas build --platform android --profile preview`.
6. On the first run, follow EAS prompts to create/link the Expo project. Keep the generated `projectId` in `app.json` under `expo.extra.eas.projectId` if EAS asks to link the project.
7. When the cloud build finishes, open the build page on the phone and download the `.apk`; allow installation from the browser/files app if Android asks.

## Important
- A GitHub repository connection is not itself an APK build service. Use EAS Build or another cloud build runner.
- Do not paste Expo passwords, GitHub tokens, Supabase service-role keys, OTPs, or recovery codes into chat.
- Before public launch, review Android background-location permissions and test location behavior on a real device.
- This is build configuration only; it does not claim that a build has run or that the app has passed device testing.

# Devbhoomi Safar — EAS Android build branch

This branch is isolated from `main` and the existing import branch.

## One-time source upload
1. Open this branch in GitHub: https://github.com/pinki0062/devbhoomi-safar/tree/expo-build-v164
2. Use **Add file → Upload files**.
3. Upload the verified master archive `Devbhoomi-Safar-Expanded-Integration-v164-Google-Maps-Deployed.zip`.
4. Rename the uploaded file to exactly `project.zip` and commit it to this branch.

The archive is expected to contain `package.json`, `app.json`, and `eas.json` at its root.

## Build
After `project.zip` is committed:
1. Open Actions: https://github.com/pinki0062/devbhoomi-safar/actions
2. Select **Devbhoomi Safar Android EAS Build**.
3. Tap **Run workflow**, select branch `expo-build-v164`, and run it.

The workflow generates a real npm lockfile on GitHub's hosted runner, checks it with `npm ci`, uses the EAS project ID confirmed in the Expo project details, authenticates with the existing GitHub Actions secret `EXPO_TOKEN`, and starts the Android preview APK build.

Never paste the Expo token into chat, source files, or commits. Keep it only in GitHub Actions secrets.

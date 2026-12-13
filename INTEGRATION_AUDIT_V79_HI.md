# Devbhoomi Safar v79 — Notification Reliability + Integration Audit

## Source correction
- Fixed the realtime notification listener's stale `page` closure. Previously, it could receive inserts while the inbox was closed but not add them to the cached inbox list.
- Realtime inserts now enter the cached list regardless of current screen, with ID de-duplication and a 50-row cap.
- Inbox refresh no longer overwrites the server-counted unread badge with a count limited to the latest 50 rows.
- Mark-as-read only decrements the unread count when the item was actually unread.

## Live Supabase checks
- `google-maps-proxy` Edge Function is ACTIVE and requires JWT.
- Taxi fare quote function selects active fare rules effective at the scheduled time.
- Driver GPS RPC restricts updates to the assigned driver's arriving/ongoing ride.
- Taxi status notification trigger exists.
- Notifications SELECT and UPDATE RLS policies restrict rows to `auth.uid()`.
- Notifications table is included in `supabase_realtime` publication.

## Integration blockers found (not guessed or marked complete)
- No SMS OTP send/verify request appears in the recent Auth logs inspected. Therefore real Twilio delivery is NOT confirmed.
- The Auth configuration screen's custom-provider endpoint has been viewed, but no API available in this workspace exposes provider secrets/configuration for verification.
- No Google Maps proxy invocation appears in recent Edge logs inspected. `google-maps-proxy` checks for `GOOGLE_MAPS_API_KEY` at runtime and returns 503 if it is missing; secret presence and a real route request remain unverified.
- No `expo-notifications` dependency or device push-token registration is present. OS push while app is closed remains unimplemented.
- Expo Snack live publish and Android APK/AAB build are not performed by this ZIP.

## Next real-world tests
1. Send one OTP to a consenting test phone and verify the code.
2. Make a test pickup/drop route request with a valid Google Maps key.
3. Run a controlled test booking with approved test driver/customer accounts.
4. Test push delivery after FCM/Expo credentials are configured.

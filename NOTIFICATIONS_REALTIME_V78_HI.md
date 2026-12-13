# Devbhoomi Safar v78 — Real-time In-app Notifications

## Completed
- Enabled `public.notifications` in the Supabase Realtime publication using idempotent migration `in_app_notifications_realtime_v78`.
- App subscribes only to INSERT events filtered by the signed-in user's own `user_id`.
- New notifications appear in the open inbox without manual refresh.
- Unread count is loaded on login, updated on new notification, and reduced when marked read.
- Existing notifications RLS remains in place; realtime subscription is user-filtered.

## Validation
- Database publication membership confirmed after migration.
- Notifications table remains protected by user-scoped SELECT and UPDATE policies.
- Source syntax/transpilation and ZIP integrity checked.

## Not yet completed
- This is real-time in-app delivery while app is active, not OS push delivery while app is closed.
- Expo push token registration, FCM/APNs credentials, and push delivery worker remain to be configured.
- SMS OTP requires a configured SMS provider and real-device test.
- Google Maps proxy is deployed, but route requests still require valid Google Maps API key and billing.

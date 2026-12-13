# Devbhoomi Safar v295 — Hotel Approval Deposit Gate Fix

- Android versionCode: 295
- Package ID: com.devboomisafar.app
- Existing project and features retained.
- Added migration `20261209_remove_hotel_security_deposit_approval_gate.sql`.
- Hotel approval no longer requires a security-deposit balance.
- Existing Admin permission, approved document, approved photo, active room/future inventory, audit log, and owner notification checks remain.

## Not yet complete / not claimed
- Unified subscription plans and trial controls for Driver, Hotel Owner, and Vehicle Owner.
- Server-side subscription expiry enforcement for Hotel Owner and Vehicle Owner.
- Live Supabase migration deployment and end-to-end role testing.
- Android APK build and device verification.

# Devbhoomi Safar v144 — Source Review & Transfer Status (1 Dec 2026)

## Archive inventory verified
- Source archive: Devbhoomi-Safar-Expanded-Integration-v144-Android-APK-Config.zip
- 333 ZIP entries; 75 SQL migration files under supabase/migrations/.
- Main app: App.js (278,390 bytes).
- Backend service: src/services/backend.js (61,659 bytes).
- Additional source includes Supabase client/maps services, tourism master data, assets, setup guides and historical v18work folder.
- Import branch: import/devbhoomi-safar-v144.

## Live Supabase migration-history check (1 Dec 2026)
- Connected project: azxlgjqxhncamdykdzjn (ACTIVE_HEALTHY).
- Supabase list_migrations returned 135 migration records.
- The v144 archive contains 75 SQL files. These are not a one-to-one match with the live migration ledger: several filenames/timestamp schemes differ, and the live ledger contains migration records not represented by the 75 archive filenames.
- This is a count and inventory-level comparison only, not proof that every SQL definition is identical or that the archive is the exact deployed source.
- No migration was applied, rolled back, repaired, or otherwise changed during this check. Do not replay the archive migrations blindly.
- Next database audit: compare normalized migration versions and inspect the actual deployed definitions of the hotel booking/inventory RPCs before proposing any change.

## Important source-derived status
The archive's own INTEGRATION_STATUS_HI.md explicitly lists several flows as incomplete or awaiting live verification. Do not treat this archive as a production-complete app merely because the UI and migrations exist.

### Hotel
- Customer hotel listing and existing multi-room booking RPC calls are present.
- Hotel owner inventory, hotel media review and owner/Admin support chat UI/service paths are described in the archive.
- The archive's HOTEL_FINAL_REVIEW_AND_BLOCKERS_HI.md says deployed definitions for create_hotel_booking, cancel_hotel_booking(p_group_id), and owner_update_room_inventory were not verified from included migrations/live DB. Transaction-level inventory locking, cancellation ownership/status/inventory release/audit, and live Android/RLS/storage testing remain unverified.
- Payment/refund settlement is intentionally pending.

### Admin and Taxi
- The archive documents Admin controls, taxi fare/security work, driver approvals, sharing taxi and hill driving windows.
- TAXI_SECURITY_AUDIT_V138_HI.md reports migration v137/v138 applied and server-side quote hardening, but real customer/driver end-to-end testing, concurrent sharing-seat tests, Google Maps secret/runtime verification, and Android build remain pending.
- SERVICE_SWITCHES_V143_TEST_STATUS_HI.md reports the v143 migration applied and static checks passed; live Admin toggle, customer visibility refresh, and ON/OFF booking rejection/acceptance tests remain pending.
- Hill driving time configuration is represented by migration/admin feature v135; do not assume actual field/device behavior is validated without live tests.

### Android build
- ANDROID_APK_BUILD_GUIDE_V144_HI.md describes EAS preview APK configuration and a cloud build procedure. It explicitly says configuration only; no APK build or device test is claimed.

## Current GitHub state
- Existing repository default branch main has not been modified by this import.
- A separate branch import/devbhoomi-safar-v144 was created.
- Six initial staging/configuration files were uploaded to project-source-v144/.
- Full App.js, backend, assets, tourism data, all migrations and remaining documents have NOT yet been transferred into GitHub.
- This status file is a review record, not a claim that the branch contains the full app.

## Safety / next actions
1. Transfer remaining archive files without overwriting the existing main branch.
2. Review package/app config against the actual archive before calling the staging folder runnable.
3. Complete a filename/version-by-version reconciliation of the 75 included SQL files against the 135 live migration records. Never replay migrations blindly.
4. Resolve/verify the Hotel booking/cancellation/inventory RPC definitions against the actual deployed schema.
5. Run real controlled Android and Supabase end-to-end tests before declaring production readiness.
6. Keep Supabase service_role credentials out of the mobile app and GitHub.

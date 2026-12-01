# Devbhoomi Safar v144 — Source Review & Transfer Status (1 Dec 2026)

## Archive inventory verified
- Source archive: Devbhoomi-Safar-Expanded-Integration-v144-Android-APK-Config.zip
- 333 ZIP entries; 75 SQL migration files under supabase/migrations/.
- Main app: App.js (278,390 bytes).
- Backend service: src/services/backend.js (61,659 bytes).
- Additional source includes Supabase client/maps services, tourism master data, assets, setup guides and historical v18work folder.
- Import branch: import/devbhoomi-safar-v144.

## Live Supabase migration-history check
- Connected project: azxlgjqxhncamdykdzjn (ACTIVE_HEALTHY).
- Supabase list_migrations returned 135 migration records.
- The v144 archive contains 75 SQL files. These are not a one-to-one match with the live migration ledger: several filenames/timestamp schemes differ, and the live ledger contains migration records not represented by the 75 archive filenames.
- This is a count and inventory-level comparison only, not proof that every SQL definition is identical or that the archive is the exact deployed source.
- No migration was applied, rolled back, repaired, or otherwise changed during this check. Do not replay the archive migrations blindly.

## Live Hotel RPC inspection (read-only)
Inspected the deployed PostgreSQL function catalog, function definitions, grants and related table constraints. No test booking or data mutation was performed.

### create_hotel_booking
- Deployed signature: create_hotel_booking(p_hotel_id uuid, p_check_in date, p_check_out date, p_guests integer, p_payment_method text, p_items jsonb), returns uuid.
- SECURITY DEFINER; search_path is set to public, pg_temp.
- EXECUTE: authenticated=true; anon=false.
- Checks authenticated customer, hotel/date validity, guest count and booking item inputs.
- Calls expire_hotel_booking_holds(), locks matching room_inventory rows in consistent room/date order using FOR UPDATE, checks that every night has inventory configured, checks available_count against requested quantity, inserts a pending booking group/hold, conditionally decrements inventory, and checks the affected row count before writing booking items.
- Related room_inventory has UNIQUE(room_id, stay_date) and CHECK(available_count >= 0).
- This is positive evidence of transaction-level inventory protection in the deployed function definition; still requires controlled concurrent end-to-end tests and inspection of the hold-expiry routine.

### cancel_hotel_booking
- Deployed signature: cancel_hotel_booking(p_group_id uuid), returns boolean.
- SECURITY DEFINER; search_path is set to public, pg_temp.
- EXECUTE: authenticated=true; anon=false.
- Requires auth.uid(); updates only a booking group owned by the caller where booking_status='pending' and payment_status='pending'; if no row matches, raises an exception.
- On successful group update, releases the reserved quantity back into room_inventory, capped at each room's total_inventory.
- No explicit SELECT ... FOR UPDATE appears in this function. The conditional UPDATE itself obtains the row lock; race behavior against hold expiry and concurrent operations still needs a controlled test.
- This function does not cancel paid/completed bookings; no refund workflow is evidenced by this function.

### owner_update_room_inventory
- Deployed signature: owner_update_room_inventory(p_room_id uuid, p_stay_date date, p_new_available_count integer, p_price_override numeric), returns boolean.
- SECURITY DEFINER; search_path is set to public, pg_temp.
- EXECUTE: authenticated=true; anon=false.
- Checks login, non-negative availability/price, and verifies the room belongs to auth.uid() via hotels.owner_id.
- Important limitation in the deployed definition: the update only succeeds when p_new_available_count <= the existing ri.available_count and <= total_inventory. So this RPC cannot increase existing availability for a date. It raises an exception when inventory is missing or the requested count would increase availability. Confirm whether this is intended before changing it.
- This is a functional limitation to verify with the product requirement, not an applied fix.

## Important source-derived status
The archive's own INTEGRATION_STATUS_HI.md explicitly lists several flows as incomplete or awaiting live verification. Do not treat this archive as a production-complete app merely because the UI and migrations exist.

### Hotel
- Customer hotel listing and existing multi-room booking RPC calls are present.
- Hotel owner inventory, hotel media review and owner/Admin support chat UI/service paths are described in the archive.
- The deployed RPC signatures now have been confirmed as above; remaining work is live Android/RLS/storage tests, controlled concurrency/expiry tests, and confirming intended inventory-increase behavior.
- Payment/refund settlement is intentionally pending.

### Admin and Taxi
- The archive documents Admin controls, taxi fare/security work, driver approvals, sharing taxi and hill driving windows.
- TAXI_SECURITY_AUDIT_V138_HI.md reports migration v137/v138 applied and server-side quote hardening, but real customer/driver end-to-end testing, concurrent sharing-seat tests, Google Maps secret/runtime verification, and Android build remain pending.
- SERVICE_SWITCHES_V143_TEST_STATUS_HI.md reports the v143 migration applied and static checks passed; live Admin toggle, customer visibility refresh, and ON/OFF booking rejection/acceptance tests remain pending.
- Hill driving time configuration is represented by migrations/admin features; actual field/device behavior still needs live tests.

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
4. Inspect expire_hotel_booking_holds() and verify its locking, ownership, inventory release and audit behavior.
5. Confirm whether hotel owners must be able to increase availability; if yes, design a safe adjustment that respects reserved rooms and concurrency before changing the RPC.
6. Run real controlled Android, concurrency, expiry, Supabase RLS/storage and payment tests before declaring production readiness.
7. Keep Supabase service_role credentials out of the mobile app and GitHub.

### expire_hotel_booking_holds (read-only live audit)
- Deployed signature: expire_hotel_booking_holds(), returns integer.
- SECURITY DEFINER; search_path is set to public, pg_temp; owner is postgres.
- EXECUTE: anon=false; authenticated=false. The function is not directly callable by either client role.
- Selects only groups where booking_status='pending', payment_status='pending', hold_expires_at is not null, and hold_expires_at <= now().
- Processes eligible groups ordered by expiry time using FOR UPDATE SKIP LOCKED, then conditionally marks the group booking_status='expired', payment_status='expired', and clears hold_expires_at.
- For successfully expired groups, restores each booking item's quantity to room_inventory for every stay date (check_in through check_out - 1), capped at hotel_rooms.total_inventory.
- The conditional status update plus clearing hold_expires_at makes subsequent runs skip already-expired groups; inventory restoration occurs only when the group update found a matching pending/unpaid row.
- Important scheduling gap: pg_cron is not installed and cron.job is not visible in this project. The only public function definition found that calls expire_hotel_booking_holds() is create_hotel_booking(). Thus expiry is invoked when a new hotel booking is created, but no periodic scheduler was found in the inspected database catalog. If no external scheduler/Edge Function invokes it, abandoned holds may remain pending past 15 minutes until another booking attempt calls the expiry routine.
- No test booking, row update, migration, or database mutation was performed. Scheduler conclusion is limited to the inspected PostgreSQL pg_cron/catalog state; external schedulers must be checked separately.

### External expiry scheduler / Edge Function cross-check (read-only)
- Supabase Edge Function inventory contains one active function only: google-maps-proxy (version 4, JWT verification enabled).
- Retrieved its deployed source. It handles Google Places autocomplete/details, Google Routes, and a taxi-booking action; it contains no hotel-hold expiry call or scheduling logic.
- The v144 ZIP contains only supabase/functions/google-maps-proxy/index.ts under supabase/functions/. A source-wide scan found no pg_cron reference and no separate hotel-expiry Edge Function/scheduler implementation.
- PostgreSQL catalog inspection found pg_cron is not installed, cron.job is not visible, and only create_hotel_booking() calls expire_hotel_booking_holds().
- Conclusion: no in-project periodic expiry scheduler is evidenced by the deployed Edge Function inventory, deployed function source, archive function inventory, or inspected PostgreSQL cron catalog. This does not rule out an external scheduler outside Supabase/project source (for example, an external worker or platform scheduler); no such external system was accessible for inspection.
- No Edge Function was deployed or modified; no database migration or data mutation was performed.

### Scheduler implementation design review (no deployment)
- Live extension inventory currently contains pg_stat_statements, pgcrypto, plpgsql, supabase_vault, and uuid-ossp. Neither pg_cron nor pg_net is installed.
- Supabase's current official Cron documentation describes pg_cron as the Postgres scheduler and supports scheduling SQL/database functions directly; pg_net is only needed for HTTP calls to Edge Functions, not for this direct database-function use case. Official references: https://supabase.com/docs/guides/cron and https://supabase.com/docs/guides/functions/schedule-functions.
- Recommended minimal design: enable pg_cron, then schedule a single database job (for example, every minute) that executes SELECT public.expire_hotel_booking_holds();. This avoids an unnecessary Edge Function, service-role secret, HTTP endpoint, or pg_net dependency.
- The deployed expiry routine already filters to expired pending/unpaid holds, uses FOR UPDATE SKIP LOCKED, conditionally changes status before restoring inventory, and caps restored inventory at total_inventory. This makes it suitable for repeated periodic invocation based on the inspected function body. The one-minute cadence means release may occur up to roughly one scheduler interval after the 15-minute hold expiry, subject to job execution delays.
- Before production enablement, confirm pg_cron availability for this project/region/plan in Supabase Dashboard, schedule under a sufficiently privileged database role, use a stable unique job name, verify cron.job and cron.job_run_details after setup, and test with controlled staging bookings (including concurrent expiry/cancel/booking) before relying on it in production.
- No extension was enabled, no cron job was created, no migration was applied, and no database data or Edge Function was changed in this design review.

### Hotel hold expiry scheduler deployed (1 Dec 2026)
- Confirmed pg_cron is available in pg_available_extensions (default version 1.6.4), then applied migration schedule_hotel_hold_expiry_every_minute.
- Migration successfully enabled pg_cron and scheduled job name devbhoomi-hotel-hold-expiry with schedule * * * * *.
- Read-only verification of cron.job confirms jobid=1, active=true, username=postgres, database=postgres, command exactly: SELECT public.expire_hotel_booking_holds();.
- Immediate read of cron.job_run_details returned no rows yet. Therefore job registration and active status are verified, but successful execution is NOT yet verified. Recheck cron.job_run_details after the next scheduler interval and confirm a succeeded run before claiming runtime success.
- No booking rows were created or changed as part of deployment. No Edge Function was deployed.

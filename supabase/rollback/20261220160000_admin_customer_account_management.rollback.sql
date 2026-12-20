-- Rollback for 20261220160000_admin_customer_account_management.sql
-- Run only after confirming the customer controls are no longer needed.
-- This removes the new booking guards and Admin RPCs. Customer role rows
-- backfilled by the migration are intentionally retained; deleting them could
-- remove pre-existing/legitimate customer roles and is not a safe rollback.

drop trigger if exists char_dham_bookings_require_active_customer on public.char_dham_bookings;
drop trigger if exists tour_bookings_require_active_customer on public.tour_bookings;
drop trigger if exists hotel_booking_groups_require_active_customer on public.hotel_booking_groups;
drop trigger if exists shared_taxi_bookings_require_active_customer on public.shared_taxi_bookings;
drop trigger if exists parcel_bookings_require_active_customer on public.parcel_bookings;
drop trigger if exists hotel_bookings_require_active_customer on public.hotel_bookings;
drop trigger if exists bookings_require_active_customer on public.bookings;
drop trigger if exists profiles_guard_account_status_change on public.profiles;

drop function if exists public.admin_set_customer_account_status(uuid, text);
drop function if exists public.ensure_my_customer_role();
drop function if exists public.admin_list_customer_profiles(text, integer);
drop function if exists private.guard_active_customer_booking();
drop function if exists private.guard_profile_account_status_change();

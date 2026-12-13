# Devbhoomi Safar — Parcel Driver Workflow Audit v276
Date: 8 Dec 2026
Source reviewed: existing recovered project `devboomi241`; live Supabase project `azxlgjqxhncamdykdzjn` (read-only inspection).

## Confirmed application behavior
- Customer selects a future scheduled Outstation Sharing trip; pickup, drop and date are checked against that trip.
- Parcel creation sends `shared_trip_id`, parcel details and optional photo. It does not assign a driver ID.
- Admin currently controls quote and status transitions: `pending -> quoted/cancelled`, `quoted -> accepted/cancelled`, `accepted -> picked_up/cancelled`, `picked_up -> in_transit`, and Admin photo proof moves `in_transit -> delivered`.
- No Driver Parcel page/action was found in the inspected App.js menu or parcel booking UI.

## Live database access findings
- `parcel_bookings` RLS policies allow authenticated customers to insert their own pending/unquoted booking and read their own booking; Admin can read via `private.admin_has_permission('booking_management')`.
- No Driver policy was returned for `parcel_bookings`.
- Admin parcel RPCs are SECURITY DEFINER and granted EXECUTE to `authenticated`; each function must enforce its own Admin permission (the inspected definitions do).
- `shared_taxi_trips.driver_id` is NOT NULL and can provide the linked trip's driver identity, but this is not equivalent to a Driver acceptance workflow.

## Required safe separation of responsibilities
- Preserve Admin quote approval/status and add a distinct Driver acceptance state. Do not let Driver use Admin RPCs.
- Driver identity must be resolved server-side from `parcel_bookings.shared_trip_id -> shared_taxi_trips.driver_id`, and verified against active/approved driver, vehicle, trip status/time and parcel eligibility.
- Do not accept driver_id, recipient phone, fare, or verification outcome as trusted client-supplied values.
- Pickup OTP destination must be the booking's sender phone; delivery OTP destination must be the booking's receiver phone. Store only hash, expiry, attempt count and verification metadata; OTP must be single-use and state-bound.
- Delivery must require recipient OTP plus signature/photo proof if that is the selected product rule. Private Storage paths must be authorized and audited.
- Parcel GPS reads must be limited to the owning customer and assigned Driver; stop/expire after cancellation or delivery.

## Current verified state (not a pass for E2E)
- Existing Admin quote/status flow: source + live RPC present; not device-tested.
- Existing Admin delivery photo-proof RPC: source/live definition present; not device-tested.
- Driver Parcel UI/RPC/RLS: absent in inspected sources/live policy list.
- Parcel OTP, receiver signature, parcel GPS table: absent in inspected live schema.
- Online gateway checkout/webhook: absent; manual subscription payment review remains separate.

## Work performed in this audit
Read-only source and live DB inspection only. No app runtime code, SQL migration, Edge Function, production data, payment settings, ZIP or APK was changed/created.

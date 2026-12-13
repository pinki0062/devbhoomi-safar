# Devbhoomi Safar — Parcel & Payment implementation gate (v275 planning)

Date: 8 Dec 2026
Working source: recovered existing project `devboomi241` (no new project)

## 1. Findings from exact source/live inspection

### Parcel
- `parcel_bookings` live schema has `shared_trip_id` (not `sharing_trip_id`) and no `driver_id`, OTP columns/table, signature path, parcel location table, or pickup/delivery verification timestamps.
- Current app writes `shared_trip_id`; the v253 DRAFT migration adds a separate `sharing_trip_id` plus cargo-zone tables. It must not be applied unchanged.
- Current customer parcel flow selects a scheduled shared trip and creates a pending parcel booking.
- Current Admin flow quotes/updates status and can upload a delivery proof photo. `admin_mark_parcel_delivered` is permission-gated and only permits `in_transit` -> `delivered`; it is an Admin proof flow, not a driver handover workflow.
- Current RLS: customer can insert own pending unquoted booking and read own bookings; Admin read is permission-scoped. No Driver Parcel policy or Driver Parcel RPC exists.
- `shared_taxi_trips.driver_id` exists. A linked trip can be the assignment authority, but only after server-side validation that the trip is scheduled/eligible, driver is approved, vehicle is approved/owned, and booking is still assignable. Never trust a `driver_id` sent by the client.

### OTP implementation reference
- `supabase/functions/taxi-ride-otp/index.ts` authenticates the bearer session, checks assigned driver, hashes OTP, expires it after five minutes, limits resend to 60 seconds and attempts to five, and reads Twilio secrets only from Edge Function environment.
- That function is hard-wired to taxi `bookings` and `taxi_ride_start_otps`; it is not a Parcel OTP implementation.

### Payments
- Live `admin_save_payment_gateway_settings` only permits `not_connected` / `disabled` and forces secret/webhook flags false.
- Admin subscription payment review is manual. No signed gateway order, payment verification, or webhook flow was found.
- Do not put Razorpay/Cashfree secrets in React Native, `.env` shipped with the app, or `app.json`. Secrets belong only in Supabase Edge Function secrets.

## 2. Safe Parcel implementation sequence (not yet implemented)
1. Keep `shared_trip_id` as the canonical existing link. Reconcile/retire the duplicate draft `sharing_trip_id` before any schema promotion.
2. Add a parcel driver workflow backed by SECURITY DEFINER RPCs with fixed `search_path` and explicit grants:
   - Driver can list only parcels linked to their own eligible `shared_taxi_trips.driver_id`.
   - Driver can accept/reject only after verifying active approved driver + approved vehicle + matching trip and valid parcel state.
   - Store a server-validated assigned driver snapshot only if required for audit; never allow client assignment.
3. Add separate pickup and delivery OTP records: booking, purpose, recipient phone snapshot, OTP hash, expiry, attempts, sent timestamp, verified timestamp, verified-by user. Never store plaintext OTP.
4. OTP Edge Function must authenticate user, verify assigned driver and state transition, rate-limit resend and attempts, use cryptographic random generation, send only through server-side SMS credentials, and make verification single-use/atomic.
5. Pickup verification permits only `accepted` -> `picked_up`; delivery verification permits only `in_transit` -> `delivered`. Recipient phone must come from verified booking details; do not infer it from arbitrary client payload.
6. Add recipient signature capture and photo proof as private Storage objects; store paths and timestamps only after authorization checks. Avoid making private proof URLs public.
7. Add parcel live-location records linked to booking and assigned driver; RLS must permit customer to see only their booking's assigned driver and Driver to write only their own active parcel location. Expire/stop updates after delivery/cancellation.
8. Add audit events for assignment, accept/reject, OTP send/verify/failure, pickup, delivery, signature/proof and location lifecycle.
9. Test RLS and RPC access as anonymous, unrelated customer, assigned customer, unrelated driver, assigned driver and Admin. Then test on two physical Android devices.

## 3. Safe payment implementation sequence (not yet implemented)
1. Choose the gateway and obtain merchant account credentials; do not invent credentials or simulate success.
2. Store keys/secrets only in Supabase Edge Function secrets. Client requests an order from a server function.
3. Server creates order using the provider API and stores order ID, amount, currency, purpose, user, status and idempotency key.
4. Verify provider callback/signature on server. Treat client success screen as untrusted. Verify webhook signature, deduplicate event IDs, and update payment/subscription in a DB transaction.
5. Keep manual Admin review as fallback, clearly labelled manual; never mark online payment successful without provider verification.
6. Test success, failure, cancellation, duplicate webhook, replay, amount mismatch, wrong user, and delayed webhook in sandbox before live mode.

## 4. Current gate / honest status
- Parcel driver assignment: NOT IMPLEMENTED.
- Parcel pickup/delivery OTP: NOT IMPLEMENTED.
- Recipient signature: NOT IMPLEMENTED.
- Parcel live tracking: NOT IMPLEMENTED.
- Admin photo proof: SOURCE + LIVE RPC EXIST; device flow not tested.
- Online gateway checkout/webhook: NOT IMPLEMENTED.
- Manual subscription payment review: EXISTS; end-to-end QA pending.
- No production migration, Edge Function deployment, payment setting, or production data was changed by this planning review.

## 5. v276 source-level follow-up (8 Dec 2026)

### Confirmed from current React Native source
- Parcel form stores `sender_name`, `sender_phone`, `sender_address`, `receiver_name`, `receiver_phone`, `receiver_address`, description, weight, dimensions, pickup date, and optional private photo path inside `parcel_details` JSON.
- `createParcelBooking()` inserts only the authenticated `customer_id` and parcel fields; it does not accept or write a `driver_id`.
- Customer parcel history reads only the customer's own `parcel_bookings` rows.
- Admin UI lists parcel bookings and updates quote/status through Admin RPCs. It displays booking data and quoted price; no Driver-specific parcel list/action is present in the inspected source.
- Current Admin delivery proof uploads a private image and invokes the Admin-only `admin_mark_parcel_delivered()` RPC.

### OTP reference review
- Taxi OTP Edge Function authenticates the caller, checks `booking.driver_id`, hashes the OTP, sets a 5-minute expiry, throttles resend to 60 seconds, limits attempts to five, and uses Twilio secrets from Edge Function environment.
- The Taxi OTP function's database transition is specific to Taxi `bookings` and `taxi_ride_start_otps`. Copying it without a Parcel-specific schema/state machine would be unsafe.
- Parcel recipient mobile numbers are already present in `parcel_details.sender_phone` and `parcel_details.receiver_phone`; which number receives pickup vs delivery OTP must be explicit in the Parcel workflow. Do not send OTP to a number supplied separately by the app at send-time.

### Implementation gate tightened
- Do not treat `shared_trip_id` alone as a completed Parcel assignment. It identifies a trip, but a Parcel booking still needs an explicit server-controlled assignment/acceptance state and a safe policy for reassignment/cancellation.
- Before migration, define whether parcel is accepted by the shared-trip driver automatically or requires driver accept/reject. Existing product flow and status model must be reconciled first.
- Do not reuse `admin_update_parcel_booking()` for Driver transitions: it is an Admin workflow and has Admin permission checks.
- No source runtime workflow, database schema, production migration, Edge Function, or payment integration was changed in this follow-up. This is an evidence-backed audit update only.

### Remaining verified blockers
1. Parcel Driver assignment and accept/reject RPC + RLS.
2. Parcel pickup and delivery OTP records, state transitions, SMS delivery and atomic single-use verification.
3. Receiver signature capture + private proof storage and authorized retrieval.
4. Parcel-specific live-location write/read/expiry lifecycle.
5. Gateway choice, merchant credentials, order creation, signature/webhook verification and idempotency.
6. Two-device Android and sandbox end-to-end tests.

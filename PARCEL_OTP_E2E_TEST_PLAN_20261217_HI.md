# Devbhoomi Safar — Parcel Pickup & Delivery OTP E2E Test Plan
**Date:** 17 Dec 2026  
**Scope:** Customer → Admin → assigned Driver → Sender Pickup OTP → Transit → Receiver Delivery OTP + proof → Customer/Admin review.

## 1. Live backend snapshot (checked 17 Dec 2026)
- Supabase project is ACTIVE_HEALTHY.
- Edge Function `parcel-otp` is ACTIVE, deployed Version 7.
- Edge Function `hotel-checkin-otp` is ACTIVE, deployed Version 1.
- `parcel_otp_challenges` exists with RLS enabled; direct anon/authenticated table privileges are revoked in the v341 migration.
- Parcel migrations are present in live migration history through the Dec 16 dispatch/route work and Dec 17 hotel check-in OTP migration.
- Current live counts at check time: `parcel_bookings = 0`, `parcel_otp_challenges = 0`, parcel-related `audit_logs = 0`. No real Parcel OTP E2E can be claimed from an empty test dataset.
- No real Twilio SMS send/receive or physical Android test has been performed in this check.

## 2. Preconditions — controlled test only
1. Use one dedicated Customer test account, one Admin/Operator with `booking_management`, and one Admin-approved Driver test account.
2. Driver must have an Admin-approved active vehicle and a valid Driver subscription/trial (or documented Admin exemption).
3. Use a scheduled Personal or Sharing Outstation route that is assigned to that Driver and vehicle. Confirm route status/departure window is eligible.
4. Create one controlled parcel booking with valid sender and receiver mobile numbers, parcel details, and selected route. Do not use a public customer's real parcel for testing.
5. Confirm Twilio credentials and sender/Messaging Service configuration are present in Supabase Edge Function secrets. Do not expose secrets in the app or test document.
6. Keep the Parcel service OFF for the public. If a controlled test requires the customer booking screen, use a short supervised test window and turn the service OFF immediately afterwards.
7. Record test booking ID, test account roles, device/app build, timestamps and result. Never record the actual OTP value in screenshots, logs or this report.

## 3. Positive end-to-end flow
### A. Customer and Admin
- Customer submits a parcel request and selects an eligible scheduled Personal/Sharing route.
- Admin quotes and accepts/assigns it using the approved workflow.
- Verify Admin cannot manually set `picked_up`, `in_transit` or `delivered`.
- Verify the assigned Driver sees only the parcel assigned to their route.

### B. Pickup
- Assigned Driver requests Pickup OTP.
- Confirm SMS reaches the sender's registered mobile number, not the receiver or an unrelated number.
- Enter the correct six-digit OTP in the Driver app.
- Expected: status changes atomically from `accepted` to `picked_up`; challenge becomes one-use/verified; an audit row is written for `parcel_pickup_otp_verified`.
- Refresh/reopen the Driver app and confirm the updated status persists.

### C. Transit
- Driver selects “Parcel को Transit में डालें”.
- Expected: only `picked_up` can transition to `in_transit`; audit row records `driver_parcel_in_transit`.
- Verify another Driver and Customer cannot perform this transition.

### D. Delivery
- Assigned Driver requests Delivery OTP.
- Confirm SMS reaches the receiver's registered mobile number.
- Capture/select both delivery photo and receiver-signature photo. Uploads must use the private `parcel-private` bucket and driver-scoped paths.
- Enter the correct receiver OTP and submit both proof files.
- Expected: status changes atomically from `in_transit` to `delivered`; both proof paths and `delivered_at` are stored; challenge is one-use/verified; audit row records `parcel_delivery_otp_verified`.
- Customer can view proof only for their own delivered parcel; Admin with appropriate permission can view proof through short-lived signed URLs. Unrelated customers/drivers must be denied.

## 4. Negative and boundary test matrix
| Test | Action | Expected result |
|---|---|---|
| Authentication | Call send/verify without a valid signed-in Driver session | Reject; no OTP or status change |
| Wrong Driver | Different approved Driver tries assigned parcel | Reject; no SMS/status change |
| Driver not approved | Pending/rejected Driver tries | Reject |
| Vehicle gate | Inactive or unapproved vehicle | Reject |
| Route assignment | Parcel not assigned to this Driver/route | Reject |
| Route status/time | Cancelled/ended/ineligible route | Reject |
| Wrong state | Pickup OTP when not `accepted`; delivery OTP when not `in_transit` | Reject |
| Wrong OTP | Enter incorrect OTP | Increment attempts; no status change |
| Attempt limit | Submit five wrong attempts for one issued OTP | Further verification rejected |
| Expiry | Submit after five minutes | Reject as expired |
| Resend cooldown | Request another OTP before 60 seconds | Reject with cooldown |
| Resend allowed | Request after cooldown | New OTP delivered; old OTP must not verify |
| One-use | Re-submit an already verified OTP | Reject |
| Pickup proof | Try to mark pickup without OTP | Reject |
| Delivery proof missing | Correct OTP but omit either delivery photo or signature | Reject; parcel remains in transit |
| Storage privacy | Unrelated user requests either proof object | Deny |
| Admin override | Admin tries pickup/transit/delivery status override | Reject |
| Audit | Complete pickup, transit, delivery | Each action has correct actor, target and timestamp |

## 5. Issues found in static review — fix before production
1. **Attempt counter resets on resend:** current Edge Function upserts a fresh challenge with `attempts: 0`. Therefore the five-attempt cap applies to each issued OTP, not cumulatively across repeated resends. Decide and enforce the intended policy before public launch.
2. **Resend cooldown race:** the current read-then-upsert sequence is not an atomic rate-limit operation. Concurrent send requests may pass the 60-second check together. Move cooldown enforcement into a database-atomic operation/locked RPC.
3. **OTP hash hardening:** current source uses plain SHA-256 over booking ID, challenge type and a six-digit OTP. Use a server-only keyed HMAC/pepper (never stored in the mobile app or database) so a leaked hash table cannot be cheaply brute-forced.
4. **Source drift:** the checked GitHub branch `feature/outstation-personal-schedules-v377` contains an older `parcel-otp/index.ts` and older Parcel migrations. Live Supabase has Version 7 and Dec 16 route/dispatch migrations that are not present in that branch tree. Reconcile the source branch with deployed function/migrations before making or deploying further code changes.
5. **Customer-facing copy:** the Parcel booking screen still says Driver handover/delivery OTP is not active, although the live backend and Driver workflow now contain OTP support. Update the wording only after the app and backend source are reconciled.

## 6. Pass criteria / release gate
- All positive steps pass on two physical Android phones (Customer and Driver) using real SMS delivery.
- All negative/boundary tests pass, including expiry, resend, attempt limit, wrong Driver, one-use, proof requirements and privacy.
- Audit rows are verified in Supabase for pickup, transit and delivery.
- Customer and Admin proof viewing works without making the Storage bucket public.
- No OTP value, service-role key, Twilio secret or private proof URL is exposed in app logs/screenshots.
- Parcel service remains OFF for public users until all criteria pass.
- No Final APK is declared ready solely from static checks; APK/device regression testing remains a separate release gate.

## 7. Test result sheet
| Stage | Result | Evidence / timestamp |
|---|---|---|
| Customer parcel request | NOT RUN | |
| Admin quote and assignment | NOT RUN | |
| Pickup SMS + OTP | NOT RUN | |
| Transit status + audit | NOT RUN | |
| Delivery SMS + OTP | NOT RUN | |
| Delivery photo + signature | NOT RUN | |
| Customer/Admin proof visibility | NOT RUN | |
| Negative/security tests | NOT RUN | |
| Full Android E2E | NOT RUN | |

**Current conclusion:** Backend components exist and are active, but Parcel E2E is NOT TESTED. Do not enable Parcel publicly or claim completion until the release gates above pass.

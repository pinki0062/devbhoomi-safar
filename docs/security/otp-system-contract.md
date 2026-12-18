# Devbhoomi Safar: Phone Verification and One-Time Booking OTP Contract

Status: owner-confirmed target behavior; implementation audit and integration still in progress. This document does not change Production.

## 1. Two separate OTP purposes

### A. First-time partner/customer phone verification
- Applies to first-time Customer, Driver, and Hotel Owner onboarding.
- NaCaller missed-call verification is the primary phone-ownership check; voice verification is the fallback where supported.
- A successful NaCaller verification is consumed once and bound to the exact normalized phone number and intended onboarding flow.
- A verification for one phone, role, or onboarding attempt must not be reusable for another.
- Do not claim a user is authenticated merely because NaCaller reports that the phone is verified. Complete the existing account/profile/role flow and establish a genuine supported Supabase Auth session before granting access.
- Keep the existing Supabase SMS login available as a fallback until the NaCaller-to-session flow is fully implemented and tested. Do not silently remove or disable it.

### B. Booking/operational OTPs
- These are NOT login OTPs and are NOT NaCaller OTPs.
- The Devbhoomi Safar backend generates a fresh cryptographically random OTP for each eligible booking event/action (for example ride start, parcel pickup, parcel delivery, or hotel check-in).
- Generate a new OTP for each new booking/event, including a repeat booking by the same customer. Never reuse a previous booking's OTP.
- Store only a keyed/hash representation of the OTP, with the booking/event ID, OTP purpose, expiry, attempt counter, and consumed/verified state.
- Verify only on the server. On success, atomically mark the challenge consumed so it can succeed only once, including under concurrent requests.
- Reject expired, wrong-booking, wrong-purpose, already-consumed, malformed, and over-attempt OTPs.
- Resending/reissuing must invalidate the prior code for that same active event; a new booking must always receive a distinct challenge.
- Do not expose the OTP in logs, analytics, database plaintext, or an unrelated client response.

## 2. Important delivery distinction
"App-generated" means the backend securely generates and verifies the transaction OTP; it does not mean a static code, a client-side generated code, or an OTP invented by ChatGPT. The delivery/display channel is a separate concern and must match the approved app flow. Do not silently substitute an SMS provider if the intended experience is in-app, and do not display a verification secret to the same untrusted client as proof of phone ownership.

## 3. Existing code findings from the current branch review
- The checked-in Expo app uses Supabase SMS OTP for sign-in through `requestOtp()` and `verifyOtp()`.
- The NaCaller Edge Function is not wired into the app's first-time Customer/Driver/Hotel Owner verification screens.
- The NaCaller Edge Function now consumes the one-time phone verification and creates a Supabase Auth magic-link handoff through the Admin API; the app exchanges its one-time token hash with `verifyOtp(type: 'magiclink')` to establish a normal persisted Supabase session. New phone-only accounts use a non-deliverable internal email alias; existing confirmed contact emails are preserved, while unconfirmed/missing Auth emails are replaced by the alias without deleting `profiles.email`. Admin accounts are explicitly blocked from this phone onboarding path. This bridge is branch-only and still requires staging/runtime testing, review of Auth provider behavior, and pre-auth abuse controls before Production.
- Parcel OTP now follows the intended in-app flow on the security branch: the verified Sender can view the Pickup OTP, the accepted verified Receiver can view the Delivery OTP, and only the assigned approved Driver can verify it. The backend generates a fresh code, stores only its hash, enforces expiry and attempt limits, and does not call an SMS provider. This change is not deployed to Production yet.
- Taxi Ride Start, Hotel Check-in and Parcel now import the same server-only `supabase/functions/_shared/otp.ts` generator and scoped hash helper. Each booking/action still gets a distinct code and database challenge; the code value is never shared across bookings or purposes. Taxi and Hotel retain their own ownership checks, expiry, attempt limits and atomic verification RPCs.
- The existing operational OTP functions and NaCaller phone-verification function must remain separate.

## 4. Required end-to-end acceptance tests
1. First-time Customer phone verification succeeds through NaCaller; replay of the same verification is rejected.
2. First-time Driver phone verification succeeds through NaCaller; replay is rejected and only the intended driver onboarding flow is advanced.
3. First-time Hotel Owner phone verification succeeds through NaCaller; replay is rejected and only the intended owner onboarding flow is advanced.
4. A returning verified user does not need a new NaCaller phone-ownership check for every booking; the normal authenticated session/role checks apply.
5. Every new booking/event receives a fresh OTP, even when the same customer books again.
6. A previous booking's OTP cannot verify a later booking or another OTP purpose.
7. A successful OTP can be consumed only once; two concurrent verify attempts cannot both succeed.
8. Expiry, wrong code, wrong booking, resend, attempt limits, cancellation, and provider/delivery failures are handled safely.
9. Customer, assigned Driver, and Hotel Owner permissions are enforced server-side for the relevant action.
10. Physical-device testing covers Customer, Driver, and Hotel Owner flows before release.

## 5. Release boundary
No Production Auth configuration, secret, database migration, Edge Function deployment, or real NaCaller/provider call is authorized by this specification. Keep the existing SMS sign-in fallback intact. Do not mark the OTP system complete until code review, automated tests, and physical-device end-to-end tests pass.

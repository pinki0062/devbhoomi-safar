# NaCaller Pre-Authentication Abuse-Control Design

Status: partially implemented on the isolated PR branch; not deployed to Production. Per-phone and hashed-IP start limits are now wired, but the trusted proxy chain has not been independently verified and no human challenge is implemented yet.

## Threat model

The NaCaller Edge Function currently has JWT verification disabled because it is being evaluated for pre-authentication use. Native app requests normally have no Origin header. CORS therefore cannot authenticate these callers, and requiring a Supabase access token before phone verification would create a circular login dependency.

Per-phone limits reduce repeated requests against one number but do not stop an attacker from rotating phone numbers. Status polling, voice-code checks, and consume also have provider/database cost and need independent controls.

## Required layered controls before any production use

1. **Human challenge before paid provider work**
   - Use a supported challenge such as Cloudflare Turnstile in an app-controlled WebView or hosted challenge page.
   - The client sends the short-lived challenge token to the Edge Function.
   - The Edge Function verifies it server-to-server using a secret stored only in Supabase Edge Function secrets.
   - Validate success, expected action, expected hostname/site, token age/expiry, and single-use/replay behavior where supported.
   - Fail closed if verification is unavailable, malformed, expired, or mismatched.
   - Never accept a client boolean such as `captchaPassed: true`.
   - Do not put the secret in the Expo bundle or source control.

2. **App/device integrity signal**
   - Evaluate Google Play Integrity for Android before paid provider actions.
   - Verify integrity tokens on the server and bind the verdict to a server-generated nonce/request.
   - Treat an installation ID or custom header as an abuse signal only, not authentication; it can be reset or forged.
   - Define a deliberate policy for unsupported devices and iOS before expanding beyond Android.

3. **Independent atomic rate and spend limits**
   - Keep the existing per-phone 3-starts/15-minute rule and 5 voice-code attempts.
   - Add separate atomic limits for challenge issuance, status polls, voice checks, and consume attempts.
   - Add global and time-window provider-call budgets, plus a circuit breaker and daily spend ceiling.
   - Use server-observed request metadata only. Do not trust arbitrary `X-Forwarded-For` or client-supplied IP headers unless the exact trusted proxy chain is established.
   - Store only keyed hashes of identifiers where practical; avoid retaining raw IP addresses unless a documented operational/legal need exists.
   - Ensure counters are concurrency-safe in Postgres/RPC, not read-then-write application logic.

4. **Provider-call minimization**
   - Do not let every client poll trigger an upstream status request.
   - Apply a minimum polling interval and cache recent provider status for a short bounded interval.
   - Make check and consume idempotent and independently rate-limited.
   - Bound provider timeouts, response sizes, and total concurrent calls.

5. **Observability and retention**
   - Log action, outcome category, latency, and opaque request correlation ID only.
   - Never log OTP/code, full phone, provider credentials, challenge tokens, or raw request bodies.
   - Define retention and cleanup for challenges, counters, and audit metadata before launch.

## Suggested request sequence

1. App requests a server challenge nonce.
2. User completes the human challenge in the approved app-controlled surface.
3. App submits the challenge token, nonce, action, and phone to the Edge Function.
4. Edge Function verifies the challenge server-side and checks replay/expiry.
5. Edge Function atomically checks the per-phone and best-effort hashed-IP start budgets. Per-action/global budgets remain to be implemented.
6. Only then may it call NaCaller.
7. Status polling is throttled and served from a short-lived cache where possible.
8. Verification consumption remains atomic and one-time.

This sequence is a design proposal. It must be validated against current Turnstile and Play Integrity documentation and the actual Expo app UX before implementation.

## Authentication/session boundary

NaCaller phone ownership verification is not itself a Supabase Auth session. Do not create an Auth user and report login success unless a supported server-side exchange returns a genuine Supabase access token and refresh token for the exact intended user.

The design must preserve role mapping and prevent duplicate or takeover accounts across Customer and Hotel Owner panels. Keep the existing Supabase SMS OTP flow available and unchanged until a supported session handoff is implemented and tested.

## Release gates

- Mock-only handler tests cover every action and failure branch.
- Challenge verification tests cover success, invalid token, expired token, replay, action/hostname mismatch, and provider outage (pending; Turnstile not yet wired).
- Atomic concurrency tests cover rate counters, challenge replay, and consume races.
- Cost controls are tested at the provider-call boundary.
- Supported Supabase Auth session issuance is proven for both Customer and Hotel Owner roles.
- Staging or equivalent isolated environment exists.
- Physical-device tests are completed.
- Explicit owner approval is obtained for any Production migration, secret, Auth setting, or deployment.

## Explicit non-actions

No challenge provider is configured, no secret is requested or stored, no Play Integrity verification is enabled, no Production database/Auth/function settings are changed, and no real NaCaller requests are made by this design document.

## Owner-confirmed product flow — December 2026

The required product behavior is:

1. **First-time phone verification:** Customer, Driver, and Hotel Owner verify their mobile number through NaCaller (missed-call verification, with voice verification as the supported fallback). This is a phone-ownership gate, not a booking OTP.
2. **After first-time verification:** The verified phone identity is associated with the correct Supabase Auth user and application role. Do not repeat NaCaller verification for every booking. Do not create duplicate users or allow a phone verified for one account to silently take over another account.
3. **Operational OTPs:** Booking and service workflows generate a fresh OTP on the trusted server/backend for each distinct booking/action (for example, parcel pickup/delivery and hotel check-in). “App-generated” means backend-generated for the app workflow; it must not be generated in the untrusted mobile client.
4. **One-time use:** Each OTP is scoped to its booking and purpose, stored as a cryptographic hash, expires after a bounded interval, has an attempt limit, and is consumed atomically. Successful verification permanently prevents replay. A new booking/action gets a new OTP; reissuing must invalidate the previous active code for that same challenge.
5. **No SMS dependency for operational OTPs:** These operational OTPs are shown/shared through the app's intended customer/driver/owner flow, not sent through SMS. NaCaller is for first-time phone verification, not delivery of every booking OTP. Never expose an OTP in logs, analytics, public database reads, or another user's app session.

## Existing implementation reconciliation required

The current checked-in functions are not yet fully aligned with this owner-confirmed flow:

- parcel-otp currently sends pickup/delivery OTPs through Twilio SMS. This must be changed to the approved in-app display/share flow only after confirming the authorized recipient and booking participants; do not expose OTPs to arbitrary callers.
- hotel-checkin-otp currently returns the generated check-in OTP in its API response. Preserve this only if the response is restricted to the authenticated booking customer and the owner receives it through the intended authorized flow; verify RLS/RPC atomic consume behavior and avoid leaking it to the hotel owner before customer sharing.
- NaCaller is currently not wired into the app login UI and its verified-phone-to-Supabase-session handoff remains unresolved. It must support Customer, Driver, and Hotel Owner first-time verification without bypassing Auth session issuance or role checks.
- Ride OTP and other operational OTP paths must be inventoried and tested against the same per-booking, per-purpose, one-time rules before claiming the OTP system is complete.

These are implementation requirements, not a claim that the changes have already been made. Keep the existing SMS login fallback intact until the supported NaCaller session handoff is implemented and tested. No Production deployment, Auth change, secret change, or live provider call is authorized by this design update.
## Code audit — existing operational OTP behavior

Audited the checked-in Expo app and Edge Functions on this branch:

- **Taxi ride start:** the Customer app requests generation for its own accepted/driver-arriving booking; the Edge Function generates the code server-side, stores a booking-bound hash, returns the code to the customer, and permits only the assigned driver to verify through an atomic database RPC. Expiry, attempt limits, and replay error paths are present. Re-generation is throttled for 60 seconds and updates the active challenge row. Runtime/concurrency tests still need to prove the database RPC guarantees.
- **Hotel check-in:** the Customer app requests generation only for today's confirmed booking; the server returns the code to the authenticated booking customer. Only the registered hotel owner can verify it through an RPC. Expiry, attempt limits, and already-used handling are present. Verify the RPC atomically consumes the code and ensure only the customer sees the code in the UI.
- **Parcel pickup/delivery:** the current driver app initiates a send action; the Edge Function sends the code to the sender/receiver through Twilio SMS. The assigned approved driver verifies it. This is inconsistent with the owner's confirmed no-SMS operational OTP design and must be redesigned so the sender/receiver sees the code in their own authorized app context, while the driver only receives a verification input and never receives the generated code.
- **Login:** current app login remains Supabase SMS OTP (`signInWithOtp` / `verifyOtp`). NaCaller is not yet integrated into the Customer, Driver, or Hotel Owner login path. A safe Auth session handoff is still a release blocker.

## Required parcel OTP redesign boundaries

Do not simply change the current `send` action to return the OTP to the driver. That would let the verifier know the secret and defeat the customer/receiver confirmation. The redesign must:

1. Allow only the authenticated booking customer/sender to generate and view pickup OTP; allow only the authenticated booking customer/receiver to generate and view delivery OTP, after verifying how parcel sender/receiver identities map to app user IDs.
2. Bind each challenge to booking ID, purpose (`pickup` or `delivery`), intended recipient user ID, assigned approved driver ID, expiry, and attempt count.
3. Return the plaintext OTP only to the intended recipient's authenticated app request. Never return it to the driver verification endpoint or expose it through general booking list queries.
4. Let only the assigned approved driver submit the OTP for verification. Consume it atomically once; wrong attempts are counted atomically; a successful challenge cannot be replayed.
5. On a new booking, generate a completely new code. On regeneration for the same still-pending challenge, invalidate the previous code and enforce a cooldown. A completed challenge cannot be regenerated.
6. Remove Twilio SMS delivery from operational parcel OTP once the recipient app flow is implemented and tested. Keep NaCaller solely for first-time mobile ownership verification.

These audit notes reflect source review, not completed implementation or runtime test results.
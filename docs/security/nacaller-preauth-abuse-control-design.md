# NaCaller Pre-Authentication Abuse-Control Design

Status: design only; not wired into the Edge Function and not enabled in Production.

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
5. Edge Function atomically checks per-phone, per-device-signal, per-action, and global budgets.
6. Only then may it call NaCaller.
7. Status polling is throttled and served from a short-lived cache where possible.
8. Verification consumption remains atomic and one-time.

This sequence is a design proposal. It must be validated against current Turnstile and Play Integrity documentation and the actual Expo app UX before implementation.

## Authentication/session boundary

NaCaller phone ownership verification is not itself a Supabase Auth session. Do not create an Auth user and report login success unless a supported server-side exchange returns a genuine Supabase access token and refresh token for the exact intended user.

The design must preserve role mapping and prevent duplicate or takeover accounts across Customer and Hotel Owner panels. Keep the existing Supabase SMS OTP flow available and unchanged until a supported session handoff is implemented and tested.

## Release gates

- Mock-only handler tests cover every action and failure branch.
- Challenge verification tests cover success, invalid token, expired token, replay, action/hostname mismatch, and provider outage.
- Atomic concurrency tests cover rate counters, challenge replay, and consume races.
- Cost controls are tested at the provider-call boundary.
- Supported Supabase Auth session issuance is proven for both Customer and Hotel Owner roles.
- Staging or equivalent isolated environment exists.
- Physical-device tests are completed.
- Explicit owner approval is obtained for any Production migration, secret, Auth setting, or deployment.

## Explicit non-actions

No challenge provider is configured, no secret is requested or stored, no Play Integrity verification is enabled, no Production database/Auth/function settings are changed, and no real NaCaller requests are made by this design document.

# D-SAFAR SOS duty monitor (source only)

24 Dec 2026. Only staging-bound source on the isolated feature branch; do not
deploy or enable outgoing push yet. The deployed staging worker v1 remains
hard-disabled. The reviewed Driver SOS abuse guard is still a separate
pending migration.

## Implemented in source
- Shared alarm controller reads the existing permission-checked
  `admin_get_sos_incident_summary()` RPC. Open count is server-authoritative.
  Realtime inbox messages are throttled refresh hints only. Acknowledgement
  clears only after a fresh count of zero; multiple open incidents keep ringing.
- Foreground 15-second repeat, 30-second fallback summary polling while on duty,
  with initial/reconnect refresh, explicit stale/denied/sound-error states,
  bounded RPC time and cleanup on account change/logout. No new DB tables.
- Android/iOS existing Admin Safety Center, Sound Test and explicit duty arming;
  generic high-importance dedicated SOS channel and 1.55 s distinct alarm,
  vibration, no unrelated notification changes. Existing Customer/Driver 112
  dialer untouched; Admin manual dialer after acknowledgement. No call-delivery
  confirmation or attempt audit beyond existing Admin status audit.
- Desktop standalone static monitor with existing email/password/security-code
  verification, then current Owner/Safety Operator permission. Auth session
  in memory (reload requires login); no service_role keys; staging URL guard.
  A dedicated open dashboard can beep repeatedly and show red alarm. Manual
  acknowledgement uses existing RPC with existing audit record. Desktop 112
  control only opens dialer on user action, requires a telephone service or
  nearby phone. No SMS integration.
- Push worker *source* updated to dedicated channel and generic payload marker;
  deployed disabled worker was not replaced.

## Local build and verification
Existing locked root dependencies must pass clean install.
`node desktop-sos/build.mjs --demo` builds fixture-only mode into
`desktop-sos-dist`; serve on localhost with `?demo=1`. With installed dependencies,
`node desktop-sos/build.mjs` builds staging-only static assets (no hosting).
Build refuses overwriting an existing output. Do not publish the build without
separate approval. Browser smoke test uses simulated SOS and mocked audio;
no real 112, notification or hosted API call.

## Before enabling background delivery
- Separately test the pending Driver SOS guard on real staging schema.
- Actual Android development/testing build must include sound, channel, opt-in
  token, FCM v1 and verified notification/audio behavior on locked screens.
  Old app versions lack the channel; prevent background sending until eligible
  devices are verified. Verify Android sound/DND settings; no bypass guarantee.
- Initial push worker currently delivers at most one distinct wake-up per
  incident/device; repeat alarms are foreground-only. A separate durable,
  bounded unacknowledged reminder schedule, expired-device cleanup and
  on-duty/backup escalation design is needed before background repeats.
- Desktop browser must remain opened, authenticated, permitted to play sound
  and awake. Closed/suspended browser, offline/switch-off device, OS silent or
  DND can prevent audio. Web push/service-worker and offline SMS/call fallback
  are not implemented. Actual sound loudness and 24x7 operations require
  human Sound Test on every duty device and backup coverage.
- Existing security warnings (including Admin RPC security-definer grants and
  leaked password protection) remain separate. Existing secret-entry flow is
  preserved, not a replacement for API permission checks. Review server-bound
  Admin second-factor/session enforcement before public hosting.
- Free Plan usage: 30s fallback means up to 2,880 summary reads per always-on
  monitor/day plus event hints; do not activate repeatedly against production.
  Review rate limits and Free capacity before 24x7 launch.

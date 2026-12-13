# Devbhoomi Safar v323 — Sharing acceptance subscription gate

- Sharing booking acceptance now checks the driver's current approved + online state.
- It requires a valid `driver_subscriptions` row: admin-exempt, active subscription not expired, or trialing subscription not expired.
- Missing/expired subscription blocks accepting a new Sharing passenger booking.
- Vehicle attached to the trip must still be active and Admin-approved.
- Existing accepted/ongoing trip lifecycle remains unaffected; this gate runs only when a driver accepts a new pending passenger booking.
- Existing reject/cancel seat-release trigger, audit event and customer notifications remain in place.

## Verification boundary

Migration is applied to the connected Supabase project. Live test passenger/driver accounts, trips and vehicles are currently absent, so acceptance behavior still needs two-account device testing. No APK is built.

Supabase migration applied: `20261209144206_sharing_subscription_accept_gate_v323`.

# Devbhoomi Safar — Taxi Audit v100

## Supabase fix
`admin_save_fare_rule` now normalizes vehicle category matching case-insensitively when deactivating an older active rule for the same terrain/category. This matches `quote_taxi_fare`, which already performs case-insensitive category matching. It also rejects NULL and numeric NaN fare inputs. Existing admin permission enforcement, SECURITY DEFINER, fixed search_path and audit log are preserved.

## Audited flows
- Customer taxi booking creation: authenticated, pickup area must be active and terrain configured, Auto only if enabled for local pickup, distance bounded and future/current schedule validated; fare quote and fare snapshot saved with booking event.
- Driver acceptance: approved + online driver, assigned service area, active approved matching vehicle, pending/unassigned booking and expiry checked under row lock; event and audit log written.
- Ride status: assigned driver only; accepted → driver_arriving → ongoing → completed, locked row and audit log.
- Customer cancellation: booking owner only; pending and unassigned only; locked row, booking event and audit log.
- Fare setup: admin permission checked; active rule lookup uses case-insensitive vehicle category and effective date.
- Sharing Taxi seat booking/cancellation/trip status and private list RPCs remain covered by v98/v99.

## Live readiness blockers (verified)
- 91 active service areas; 0 have Hilly/Plain terrain assigned.
- 0 active fare rules.
- 0 driver profiles, 0 vehicles, 0 taxi bookings, 0 sharing trips, 0 sharing bookings.
- No fake production records or assumed fare/terrain values were inserted.

## Important integration caveat
The current booking client supplies `distance_km` and labels the source as `google_directions` or `manual_provisional`. The database validates bounds and stores the source in the fare snapshot, but it does not independently verify the route distance with Google. Before production fare collection, route distance must be server-verified through the configured Maps provider; manual provisional distance must not be treated as a final customer charge.

## Testing status
Static code review and live Supabase schema/function/permission checks completed. Real mobile two-account booking tests remain pending because no real driver profile/vehicle or bookings exist in the database.

## Live readiness correction (v149 — 01 Dec 2026)
The historical readiness counts above are superseded by `TAXI_LIVE_READINESS_CORRECTION_V149_HI.md`:
- Terrain configured: 91/91 (71 Hilly, 20 Plain), not 0/91.
- Hilly driving windows configured: 0/71.
- Active fare rules: 0; approved drivers: 0; active vehicles: 0.

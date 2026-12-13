# Devbhoomi Safar v97 — Driver Ride Refresh Visibility

## Expo changes
- Driver ride feeds refresh independently (Open Taxi Rides, Active Rides, Sharing Trips).
- Partial failures are now shown visibly in the Driver Rides screen instead of only being written to console.
- Last refresh is labelled as a check time, so it does not imply every feed succeeded.
- Online-only, Rides-screen-only 15-second refresh and all existing backend authorization checks remain unchanged.

## Supabase audit
- Confirmed the open-ride list requires an approved, online driver, assigned service area and active approved matching vehicle.
- Confirmed ride acceptance rechecks eligibility, service-area match, vehicle approval, pending/unassigned status and expiry under row lock.
- Confirmed status updates enforce accepted -> driver_arriving -> ongoing -> completed and write booking events plus audit logs.
- Confirmed customer cancellation only applies to the customer's own pending, unassigned booking and is audited.
- All five audited RPCs are SECURITY DEFINER; anon cannot execute and authenticated can execute.
- No database migration was required.

## Live test status
- No fabricated test records were created. The connected project currently has no real taxi booking/driver/vehicle records, so the full two-device E2E test remains pending.
- This ZIP does not automatically publish to Expo Snack.

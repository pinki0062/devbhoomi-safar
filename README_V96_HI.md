# Devbhoomi Safar v96 — Driver Ride Feed Reliability

## Expo changes
- Driver open taxi rides, active taxi rides and Sharing Taxi trips now refresh independently.
- Automatic 15-second refresh continues even if one feed's RPC fails.
- Manual refresh uses the same independent behavior.
- Last refresh time updates after the refresh attempt.
- Existing online-only, rides-screen-only polling and backend permission/eligibility checks are preserved.

## Supabase
- No schema or RPC changes were needed.
- Verified that `driver_list_open_taxi_bookings()`, `driver_list_my_active_taxi_rides()` and `driver_list_my_sharing_trips()` exist in the connected Supabase project.
- No test bookings, drivers, vehicles, fares or notifications were fabricated.

## Live testing
- Real two-device customer/approved-driver test is still pending.
- Expo Snack is not automatically published by producing this source ZIP.

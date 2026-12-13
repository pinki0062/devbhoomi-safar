# Devbhoomi Safar v322 — Admin-approved trip seat count

- v321 security fix retained: customer clients cannot call legacy count-only seat booking RPC.
- New server RPC `create_sharing_trip_from_approved_seat_layout` derives `total_seats` from the Admin-approved physical seat layout.
- Client-supplied seat count is ignored for final trip capacity.
- RC passenger capacity remains the upper bound; Admin may approve a smaller safe operational passenger layout.
- Example: verified RC passenger capacity 9, Admin-approved physical passenger seats 6 => published trip capacity 6.
- Driver app now calls the server-authoritative RPC and explains that the physical layout controls trip seats.

## Verification boundary

Source-level checks only. Live migration deployment, seat map concurrency, driver publish, driver accept/reject, cancellation, Realtime, OTP, Maps/GPS and Android device tests are still pending. No APK is claimed.

## Supabase deployment record

- v317 applied migration version: `20261209143846`.
- v322 physical-seat migration applied version: `20261209143933`.
- These exact filenames are retained in this archive to keep the source migration history aligned with the connected Supabase project.

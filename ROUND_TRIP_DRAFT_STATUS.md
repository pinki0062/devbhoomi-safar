# Round trip — draft, not a release

Base: 7dba0083231bb96a479550f8639654af03598bd4. User-approved design untouched. Sharing drivers publish both directions for the same approved vehicle. Outbound and return are separate trips with separate fares and seat inventories; customer can reserve both sets of seats atomically, and driver confirms each direction separately. Return-only passengers use normal One Way search. Return pickup is self pickup; outbound home pickup rules remain unchanged.

## Release blockers
- Personal round trip still requires a secure single-vehicle reservation across the entire outbound/return interval and server-side return fare calculation. It remains disabled; never book a return journey as a one-way journey.
- The existing staging Google Maps proxy explicitly responds 503 to resolve_pickup_area requests. The free route/Places and both directional service-area checks must work before any publication can be tested. No verification bypass, no paid service, no production change.
- This draft calls the existing authenticated publishing pattern. Before applying the migration or deploying the APK, move both-leg distance/duration and area verification into a server-authenticated publishing path (not client-trusted parameters). Test conflicts with all applicable existing driver/vehicle reservations, both leg fare/seat snapshots, rollback if a leg fails, cancellation and independent confirmation.
- JS/JSX syntax parsed locally. No migration applied, no real trips or bookings created, no APK built, no Maestro test altered or passed. This branch is intentionally not merged or deployed.

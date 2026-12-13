# Devbhoomi Safar v253 — Implementation Progress

**Source:** v252 ZIP extracted to the isolated audit workspace.  
**Production database:** Read-only inspection only; no DDL/DML executed.  
**Main branch:** untouched.

## Completed in the isolated v252 copy

1. Added `supabase/migrations/20261207_sharing_seat_layout_parcel_capacity_v253_draft.sql` as a **draft, not production-ready** schema migration.
2. Draft schema introduces:
   - vehicle-specific passenger seat layout records with front/middle/rear zones;
   - per-trip seat inventory with available/pending/confirmed/parcel-reserved/closed states and unique `(trip_id, seat_code)`;
   - per-trip cargo zones with weight, volume and dimension limits;
   - optional parcel-to-sharing-trip and cargo-zone references, review state and dimensions.
3. Existing trip and booking rows are not backfilled with fabricated seat numbers.
4. Direct client writes are not enabled; matching secure RPCs and read policies are still required.

## Not yet implemented / release blockers

- Atomic RPC to snapshot approved vehicle seat layout at trip publication.
- Atomic seat-number booking RPC; adapt existing pending/accept/reject/release/fare cutoff logic.
- Public sanitized trip-list RPC for `anon` and `authenticated` roles.
- Driver capacity/mode RPC and safe cargo-zone reservation / parcel acceptance workflow.
- Fare calculation for seat-position surcharge and parcel earnings ledger.
- App UI: seat map, public feed before login, driver passenger/parcel capacity controls.
- RLS policy review, concurrency tests, Android OTP/Maps/GPS/end-to-end tests.

**Important:** The SQL draft has not been applied or validated against a disposable Supabase database. It must be reviewed and paired with RPC/security migrations before any deployment.

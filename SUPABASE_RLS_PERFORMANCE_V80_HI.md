# Devbhoomi Safar v80 — Supabase RLS Performance Optimization

## Applied to Supabase
Migration: `rls_auth_uid_initplan_optimization_v80`

- Updated 21 existing public-schema RLS policies.
- Wrapped row-invariant `auth.uid()` references in `(select auth.uid())`.
- No table data, ownership rules, roles, grants, or policy intent were changed.
- Affected modules include hotel booking groups/items, hotel documents/images/rooms, hotel support chat, hotel/room inventory, shared taxi trips, and tour bookings.

## Verification
- Post-migration SQL check: `remaining_unwrapped_uid_policies = 0`.
- Performance advisor no longer reports the `auth_rls_initplan` finding.
- RLS remains enabled. `taxi_driver_locations` still has no direct user-facing policies; access remains through its guarded RPCs.

## Why
Supabase's current RLS guidance recommends wrapping stable auth helpers in a scalar SELECT so PostgreSQL can evaluate them once per statement rather than repeatedly per candidate row. This is a performance-only predicate rewrite.

# Devbhoomi Safar v80 — Paired App + Supabase Update

This backup preserves the v79 app and includes the exact Supabase migration applied in this phase.

## v80
- Supabase: optimized 21 RLS policy expressions without changing access rules.
- Verified: zero remaining public RLS policies with unwrapped `auth.uid()` references in the audited set.
- Added the applied migration SQL under `supabase/migrations/`.
- See `SUPABASE_RLS_PERFORMANCE_V80_HI.md`.

No paid provider or paid service was configured in this phase. Expo Snack publishing / Android build still requires the app project to be imported or updated in Expo; this ZIP alone does not publish to Snack.

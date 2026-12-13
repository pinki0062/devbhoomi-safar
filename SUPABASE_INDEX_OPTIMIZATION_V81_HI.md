# Devbhoomi Safar v81 — Foreign Key Index Optimization

## Supabase update applied
Migration: `foreign_key_index_optimization_v81`

- Added missing indexes to public-schema foreign-key columns.
- No table rows, role grants, RLS policies, or business rules were changed.
- Verification query reports `missing_fk_indexes = 0`.

## Advisor status after v80 + v81
- The prior `auth_rls_initplan` warning is no longer present.
- The unindexed foreign-key finding is no longer present.
- Remaining performance notices: unused-index informational findings and multiple permissive policies warnings. These are not blindly removed because indexes may be useful as usage grows, and permissive policies may represent intentional OR-combined access for customers, hotel owners, drivers, and admins. Any consolidation requires a policy-by-policy access review.

## Expo/source
- The app source is preserved from v80.
- No paid integrations were activated.
- This ZIP includes both v80 and v81 SQL migrations for reproducible project backup.

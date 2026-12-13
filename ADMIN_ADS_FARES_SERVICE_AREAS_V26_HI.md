# Devbhoomi Safar — Admin write permissions (v26)

## Live Supabase changes applied

- Added `service_area_management` to the Owner-controlled Operator permission catalogue.
- Added `admin_save_ad(...)` and `admin_set_ad_status(...)`; both require `advertisements` permission.
- Added `admin_save_fare_rule(...)`; requires `fare_management`, validates hilly/plain area and non-negative rates, and turns off the prior active rule for the same vehicle/area.
- Added a partial unique index so only one active fare rule exists for an area/vehicle pair.
- Added `admin_save_service_area(...)`; requires `service_area_management` and upserts using the existing district/locality unique key.
- All four Admin RPCs deny PUBLIC/anon execution and grant execution only to authenticated users; each function performs its own permission check.
- Admin write operations are exposed through RPCs; direct table write policies were not added. Existing public read policies remain.

## Verification

- All four new RPCs exist, have authenticated EXECUTE, and deny anon EXECUTE.
- Operator permission management RPCs remain Owner-only.
- No duplicate active fare rules existed before adding the unique index.
- Existing `ads`, `fare_rules`, and `service_areas` RLS policies remain SELECT-only.

## Not completed / manual verification needed

- Actual Owner and Operator login-based RPC tests have not been run.
- UI screens have not been wired to these RPCs in this database-only change.
- Supabase Security Advisor still reports SECURITY DEFINER warnings for authenticated RPCs. Those are not blindly revoked because app workflows need them; each requires individual functional and authorization tests.
- Supabase Auth leaked-password protection remains disabled. Enable it in Supabase Dashboard → Authentication → Settings / Password Security → Leaked password protection. The live project tool did not expose an Auth configuration update action.

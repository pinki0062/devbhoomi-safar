# Devbhoomi Safar v75 — Fare Rule validation

## Update
- Admin Fare Rule save now validates Hilly/Plain area type and vehicle category.
- Base fare, per-kilometre, waiting and night rates must be valid non-negative numbers.
- Effective date/time is validated before the RPC call.
- Existing Fare Rule edits keep their ID and update the same record; create and activate/deactivate UI was already present and is retained.
- Existing server-side permission checks and audit logging remain in place.

## Validation
- App.js passed TypeScript JSX transpilation diagnostics and Node syntax validation.
- ZIP archive integrity checked after creation.

## Notes
- No test Fare Rule or advertisement was inserted into the live database. Both tables currently have zero records.
- This source ZIP update does not publish the Expo Snack.

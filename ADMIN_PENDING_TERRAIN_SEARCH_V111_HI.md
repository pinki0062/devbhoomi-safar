# Devbhoomi Safar v111 — Pending Terrain Filter & Locality Search

## Expo Admin Service Area screen
- Added district/locality text search for the service-area list.
- Added a toggle to show only Active service areas whose `area_type` is missing or invalid (Pending Terrain).
- Added a reset action to clear both search and filter.
- Added a no-results message and visible-result count.
- Existing district grouping, bulk selection, explicit Hilly/Plain actions, Auto enablement, active/inactive controls, and server-side permission checks remain unchanged.

## Safety
- This update does not classify any area automatically.
- It does not modify service-area rows or fare rules in Supabase.
- Only an Admin's existing explicit save action writes a terrain classification.
- Inactive areas are excluded from Pending Terrain Only because fare-readiness counts active areas only; they remain visible in the full list.

## Validation
- `App.js` TypeScript transpile diagnostics: 0 errors.
- `src/services/backend.js` TypeScript transpile diagnostics: 0 errors.
- No Supabase migration was required; existing secure read/write RPCs are reused.

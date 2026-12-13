# Devbhoomi Safar — V16 Admin Dashboard Update

## Added
- Added a dedicated Admin Dashboard menu entry in Hindi and English.
- Dashboard summary reads existing backend resources for pending drivers, pending hotels, pending hotel photos, pending hotel documents, recent bookings, open complaints, and recent profiles.
- Dashboard tiles open the corresponding existing Admin review/list sections.
- Added a refresh action.

## Important scope notes
- Counts are based on existing list queries and their current limits; they are not lifetime totals, financial ledger values, or revenue reports.
- No new database table or migration was introduced.
- The dashboard uses existing authenticated backend methods and existing RLS/RPC policies.
- Live Supabase authorization, RPC availability, Expo device rendering, and real account tests remain pending.
- Ads management, operator role/permission management, service-area controls, finance/refunds, and audit workflows remain incomplete.

## Static validation
- `node --check App.js` passed.
- `node --check src/services/backend.js` passed.
- ZIP integrity check performed on the generated archive.

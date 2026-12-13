# Devbhoomi Safar v27 — Admin UI + Supabase Integration

## इस चरण में किए गए बदलाव

### Expo / React Native
- मौजूदा Admin screens को live Supabase RPC contracts से जोड़ा।
- Ads list/create/approve/reject/pause/activate flows को सही RPC parameters दिए।
- Fare Rule create/list को permission-checked RPCs से जोड़ा; direct table insert हटाया।
- Service Area list/save/status toggle को live RPCs से जोड़ा।
- Operator account list/save/activate के RPC names और parameter names को live database से मिलाया।
- Operator permission picker में `service_area_management` जोड़ा।
- Admin dashboard में किसी Operator के पास कुछ permissions न होने पर पूरा dashboard fail न हो, इसके लिए restricted counts को unavailable (`—`) रखा।
- Hindi और English labels में Admin fields जोड़े।

### Supabase
- `admin_list_ads()` — advertisements permission check के साथ सभी ads list करता है।
- `admin_list_fare_rules()` — fare_management permission check के साथ fare rules list करता है।
- `admin_list_service_areas()` — service_area_management permission check के साथ service areas list करता है।
- इन RPCs को `authenticated` तक सीमित किया; `anon`/`PUBLIC` execution revoke किया।

## Permission requirements
- Ads: `advertisements`
- Fare rules: `fare_management`
- Service areas: `service_area_management`
- Operator account management: Owner-only

## Testing status
- Live Supabase migration successfully applied.
- Live RPC names/parameters verified against the project schema before Expo wrappers were updated.
- `src/services/backend.js` passed `node --check` syntax validation.
- Full Expo bundle/build and real Owner/Operator Android end-to-end tests have NOT been run in this environment. Run `npm install` and `npx expo start` from the project root, then test with real authenticated accounts.

## Important
Use `devbhoomi-v26-build/` root project files in this ZIP. `v18work/` is a historical nested copy retained for reference; it is not the active root source.

# v102 — Admin Taxi Setup Readiness

## क्या जोड़ा
- Admin-only `admin_get_taxi_setup_readiness()` RPC जो Service Area Terrain, Active Fare Rules, Driver Approval/Online, Approved Vehicles और Taxi Booking counts देता है।
- RPC `SECURITY DEFINER`, fixed `search_path`, permission gate और PUBLIC/anon revoke के साथ है। केवल service-area, fare या driver-verification permission वाले Admin/Operator इसे चला सकते हैं।
- Admin Service Areas स्क्रीन में अब पूरा Taxi readiness snapshot और Refresh बटन दिखता है।
- Existing bulk Hilly/Plain tools और Fare Management को जस का तस रखा गया है। किसी locality का terrain या किराया अनुमान से नहीं भरा गया।
- ZIP में deployed `google-maps-proxy` v2 Edge Function source भी शामिल है।

## Live Supabase स्थिति (30 Nov 2026)
- Active Service Areas: 91
- Terrain pending: 91
- Active Fare Rules: 0
- Driver Profiles: 0
- Approved & Active Vehicles: 0
- Taxi Bookings: 0

## सुरक्षा
- Readiness RPC aggregate counts और fare coverage labels देता है; किसी Driver/Customer का निजी विवरण नहीं लौटाता।
- RPC direct anonymous access बंद है; authenticated execute permission के बाद भी अंदर Admin permission check लागू है।
- No fake data created. No terrain/fare rates guessed.

## Testing
- App.js and backend.js TypeScript transpile diagnostics: 0.
- Live Supabase function grants verified: SECURITY DEFINER=true, anon execute=false, authenticated execute=true.
- Expo Snack is not automatically published by ZIP export. Real mobile test remains pending.

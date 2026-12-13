# v302 — Driver Defined Routes और Admin Route Monitor

- Driver की Sharing Trip अब Google Places से सत्यापित किसी भी गाँव, कस्बे, जिले या राज्य के Pickup/Drop पर प्रकाशित हो सकती है।
- Outstation Sharing Trip के लिए Admin की पहले से भरी Service Area सूची अनिवार्य नहीं।
- Approved + Online Driver, Admin-approved Active Vehicle, RC capacity, Google Place IDs/coordinates और 2 घंटे की advance departure validation बनी रहती है।
- Admin का पुराना fixed-route-fare locality picker हटाकर Driver Route Monitor लगाया गया है। Admin अधिकतम 500 नवीनतम प्रकाशित Trips, Driver ID, Vehicle ID, route, departure, seats और fare देख सकता है।
- Service Area/Terrain controls Local Taxi के लिए बने रहते हैं; वे Outstation route whitelist नहीं हैं।
- Migration: `20261209120000_driver_defined_routes_admin_monitor_v302.sql` — Supabase पर deploy करना आवश्यक है।

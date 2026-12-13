# Devbhoomi Safar v314 — Outstation Stop Service-Area Guard

- Outstation Personal route के अधिकतम 2 intermediate stops का मौजूदा नियम बरकरार।
- हर stop में address अनिवार्य; latitude/longitude pair और valid range जाँची जाती है।
- हर stop का locality Admin की active `service_areas` सूची में होना जरूरी है।
- केवल `service_role` server-side RPC चला सकता है; authenticated/anon execution revoke है।
- Existing RTO fare, server-verified route distance, booking wrapper और route stop storage सुरक्षित।

## Verification
- Live Supabase migration `outstation_stop_service_area_guard_v314` सफलतापूर्वक लागू।
- Android device test, live route booking test और GPS polygon geofence अभी प्रमाणित नहीं हैं।
- यह locality allowlist है, polygon geofence नहीं।

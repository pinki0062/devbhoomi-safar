# Devbhoomi Safar Taxi Only v224

- Scooter category जोड़ी: Driver Vehicle Registration, Local Taxi booking और Admin Fare Rules में।
- Fare coverage अब 10 संयोजन दिखाता है: Hilly/Plain × Scooter/Bike/Car/Auto/Taxi.
- Scooter/Bike केवल Local ride के लिए हैं; Personal Outstation और Sharing में केवल Car/Taxi उपलब्ध हैं।
- Sharing picker केवल Admin-approved और Active Car/Taxi दिखाता है; Supabase में पहले से मौजूद database trigger भी केवल Car/Taxi स्वीकार करता है।
- Admin Service Area card में प्रत्येक Active locality के लिए Scooter/Bike की अधिकतम Local दूरी सेट करने का control जोड़ा; यह existing permission-checked RPC `admin_set_two_wheeler_distance_limit` का उपयोग करता है।
- पहाड़ी क्षेत्रों में UI 15–20 KM के बीच दूरी सीमा अनिवार्य करता है।
- Taxi Setup Readiness में Hill Driving Time और Scooter/Bike Distance के pending counts जोड़े।
- कोई fare rate, hill driving time, two-wheeler distance value, driver approval या service switch अनुमान से set नहीं किया गया।
- Android versionCode: 224.

## Live backend audit (2026-12-05)
- Active Service Areas: 91
- Hill Driving Time pending: 71
- Scooter/Bike distance limit pending: 91
- Fare Rules: 0
- Approved Drivers: 0
- Approved Active Vehicles: 0
- Local Taxi / Outstation Taxi / Sharing Taxi service switches: OFF

- Android package ID को मौजूदा प्रकाशित ऐप के साथ संगत रखा: `com.devbhoomisafar.app` से `com.devboomisafar.app` (ताकि पुराने ऐप के ऊपर update install हो सके)।
- Android package ID को मौजूदा v219 ऐप के समान `com.devbhoomisafar.app` रखा गया है, ताकि नया APK उसी ऐप के ऊपर अपडेट हो सके।

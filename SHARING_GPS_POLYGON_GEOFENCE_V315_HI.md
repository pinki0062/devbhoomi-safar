# Devbhoomi Safar v316 — Sharing Stop GPS Polygon Geofence

## v316 सुधार
- v315 geofence migration को unique migration timestamp के साथ v316 में समेकित किया गया है। Live project की migration history में duplicate versions नहीं मिले।
- Admin Service Area Management में प्रत्येक area के लिए GeoJSON Polygon editor जोड़ा गया है; save RPC में `service_area_management` Admin permission check है।
- GeoJSON coordinates क्रम [longitude, latitude], closed rings और coordinate range की जाँच server-side होती है।
- Outstation Personal में अधिकतम 2 Stops; प्रत्येक Stop का address और GPS pair जरूरी है।
- Locality को comma-separated address component से match किया जाता है; ambiguous locality पर booking fail-closed reject होती है।
- Polygon missing, malformed या GPS point बाहर होने पर booking reject होती है।
- Existing server-side fare/RTO wrapper और bookings.route_stops संरक्षित हैं।

## जरूरी deployment/data blocker
- Live Supabase में 91 Active Service Areas हैं; अभी 0 में Polygon boundary है।
- इस ZIP में boundaries generate नहीं की गई हैं; authoritative/surveyed GeoJSON Admin द्वारा upload करना होगा।
- Migration deploy नहीं हुई है; deploy से पहले staging पर SQL validation जरूरी है।
- Live Android GPS/booking tests बाकी हैं। APK build नहीं किया गया।

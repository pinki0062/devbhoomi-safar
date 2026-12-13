# Devbhoomi Safar v311 — Personal Booking RTO Fare Fix

- Outstation Personal booking creation अब उसी nearest approved/online driver के Admin-approved RTO fare rule से fare snapshot बनाती है जिसका उपयोग fare preview करता है।
- Local booking का existing Admin terrain-based `fare_rules` calculation सुरक्षित है।
- Server-verified Google Routes और OpenRouteService route-distance sources स्वीकार किए जाते हैं; client-provided unverified distance स्वीकार नहीं होती।
- Auto केवल enabled Plain-area Local booking में; Bike/Scooter केवल Local और Admin distance limit के भीतर।
- Outstation Personal में Auto/Bike/Scooter निषिद्ध और Pickup GPS अनिवार्य।
- यह SQL migration source ZIP में जोड़ी गई है। इसे live Supabase में apply और Android पर end-to-end test किए बिना live behavior को verified न मानें।

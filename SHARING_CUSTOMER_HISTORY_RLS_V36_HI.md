# Devbhoomi Safar — Sharing Taxi History RLS सुधार (v36)

## इस अपडेट में
- Customer Sharing Taxi Booking History के लिए `get_my_sharing_bookings()` RPC उपलब्ध है।
- Customer अपनी बुक की हुई trip का pickup, drop, departure, driver reference और trip status देख सकता है।
- `shared_taxi_trips` पर authenticated customer SELECT policy जोड़ी गई: ग्राहक केवल वही trip पढ़ सकता है जिसके लिए उसकी अपनी booking मौजूद है।
- इससे trip `started` या `completed` होने पर भी ग्राहक की पुरानी booking history से trip विवरण छिपेगा नहीं।
- अन्य ग्राहक की trips निजी रहेंगी; public scheduled-trip listing और driver/admin policies बनी रहती हैं।

## जाँचे गए RPC
- `cancel_sharing_booking(uuid)` — authenticated only
- `get_my_sharing_bookings()` — authenticated only
- `driver_list_my_sharing_trips()` — authenticated only
- `driver_update_sharing_trip_status(uuid,text)` — authenticated only

चारों RPC के लिए anon EXECUTE=false और authenticated EXECUTE=true सत्यापित।

## Expo source review
- `App.js` और `src/services/backend.js` में Customer history/cancel और Driver trip list/status actions के references मौजूद हैं।
- `node --check App.js` और `node --check src/services/backend.js` सफल।
- ZIP integrity check सफल।

## अभी वास्तविक परीक्षण बाकी
- Android पर customer और driver के अलग-अलग OTP accounts से end-to-end test।
- Booking -> history -> cancellation -> seats release; और driver publish -> start -> complete flows।
- इस वातावरण में वास्तविक Android device/app session उपलब्ध नहीं है; इसलिए इन्हें device-tested घोषित नहीं किया गया है।

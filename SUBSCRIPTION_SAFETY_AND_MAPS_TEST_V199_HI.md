# Devbhoomi Safar v199 — Subscription सुरक्षा और Multi-Stop जाँच

## Subscription सुरक्षा नियम
- Subscription केवल Driver के लिए है; Customer और Hotel Owner पर लागू नहीं।
- Driver की पुरानी कमाई और मौजूदा `payments` history को migration छूती नहीं है। Subscription payment/event history पर DELETE रोक है।
- Subscription समाप्त होने पर नई pending Ride स्वीकार नहीं होगी। पहले से accepted/ongoing Ride पर यह रोक नहीं लगती।
- Trial Admin द्वारा Driver approval के बाद शुरू होता है; `driver_subscriptions.driver_id` unique होने से एक Driver का दूसरा trial नहीं बन सकता।
- Admin payment review table में विवाद दर्ज/जाँच/resolve कर सकता है।
- Plans: ₹10/1 दिन, ₹59/7 दिन, ₹199/30 दिन; auto-renew नहीं।

## लागू स्थिति
- Supabase migration `20261203_driver_subscription_safety.sql` लागू की गई।
- Edge Function `google-maps-proxy` version 6 deployed है; route request intermediate stops स्वीकार करता है।
- `GOOGLE_MAPS_API_KEY` secret का value सुरक्षा कारणों से tool से पढ़ा/प्रकट नहीं किया जा सकता। उपलब्ध management tools में secrets-list/check operation नहीं है, इसलिए key configured होने की पुष्टि बाकी है।
- Android physical-device end-to-end booking test इस environment से नहीं किया जा सकता।

## Android test checklist
1. Supabase Dashboard → Project Settings → Edge Functions → Secrets में `GOOGLE_MAPS_API_KEY` मौजूद हो; key में Routes API और Places API enable हों तथा billing सक्रिय हो।
2. Expo app खोलें → Outstation Personal → Pickup/Drop भरें → 2 Stops जोड़ें → क्रम बदलें → Route Calculate करें।
3. Google route distance/duration واپس آئے؛ stop reorder करने पर route/distance دوبارہ calculate ہو۔
4. Booking करें؛ Supabase `bookings.route_stops` में वही क्रम और booking row में Google-verified total distance source verify करें।
5. Approved Driver + active/trial subscription से नई pending ride accept हो। Expired/inactive subscription से नई ride accept न हो।
6. पहले से accepted/ongoing ride को पूरा करके देखें।
7. Customer और Hotel Owner accounts में subscription restriction न दिखे।

## सीमाएँ
यह संस्करण backend/database सुरक्षा लागू करता है। Driver subscription purchase/renewal screens और Admin dispute-management UI अलग UI integration चरण हैं; उन्हें उपलब्ध UI में जोड़ना और Android पर परीक्षण करना बाकी है।

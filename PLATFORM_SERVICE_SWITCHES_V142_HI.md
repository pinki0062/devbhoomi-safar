# Devbhoomi Safar — Platform Service Switches v142

## क्या जोड़ा गया
- Admin Panel में `Service ON / OFF` स्क्रीन।
- Owner तथा `service_area_management` अनुमति वाले Admin Operator सेवा स्थिति बदल सकते हैं।
- Hotel, Tour Packages, Tour Operator, Local Taxi, Outstation Taxi, Sharing Taxi और Parcel के अलग switches।
- Customer Panel में बंद सेवाओं के entry cards छिपते हैं।
- Service settings Supabase RPC से पढ़ी जाती हैं; Admin बदलाव dedicated RPC से audit log के साथ सेव करता है।
- Taxi booking, shared trip creation और sharing seat booking पर database trigger gate भी जोड़ा गया है, ताकि केवल UI छिपने पर निर्भरता न रहे।

## शुरुआती settings
- hotel: ON
- tour_packages: ON
- tour_operator: ON
- local_taxi: OFF
- outstation_taxi: OFF
- sharing_taxi: OFF
- parcel: OFF

## Supabase migrations
1. `platform_service_switches_agency_first_v1`
2. `enforce_platform_taxi_service_switch_v1`
3. `fix_platform_service_audit_target_v1` (audit log target UUID को null रखकर service key metadata में दर्ज करता है)

## जरूरी परीक्षण
- वास्तविक Admin Owner/अनुमत Operator से settings screen खोलें।
- Taxi OFF रहते हुए customer taxi entry छिपी होनी चाहिए।
- Taxi OFF रहते हुए direct booking attempt database trigger से reject होना चाहिए।
- Admin toggle ON करने के बाद customer app settings refresh/relaunch करके Taxi card देखे।
- Driver द्वारा Sharing Trip publish और customer द्वारा seats book करना Sharing Taxi ON होने के बाद ही संभव होना चाहिए।

Live Android/Expo runtime परीक्षण इस ZIP के भीतर से नहीं किया जा सकता; इसे फोन पर चलाकर जाँचना बाकी है।

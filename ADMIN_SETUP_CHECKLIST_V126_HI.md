# Devbhoomi Safar — Admin Taxi Setup Checklist v126

तारीख: 30 November 2026
आधार: v125 ZIP और Supabase live read-only जाँच।

## Live स्थिति
- Active Service Areas: 91 (13 जिले)
- Terrain configured: 0; pending: 91
- Active Fare Rules: 0
- Fare Coverage: 0/10 (Hilly/Plain × Scooter/Bike/Car/Auto/Taxi)
- Approved Drivers: 0
- Approved Active Vehicles: 0

## इस increment में जोड़ा
1. `SERVICE_AREA_TERRAIN_CONFIRMATION_V126.csv`: 91 Active localities की पुष्टि शीट। `Confirmed_Terrain` में केवल स्थानीय/व्यावसायिक रूप से जाँची हुई `hilly` या `plain` वैल्यू भरें। Mixed/uncertain locality को खाली रखें और Notes में लिखें; बिना पुष्टि bulk apply न करें।
2. `FARE_RULE_APPROVAL_V126.csv`: 10 fare coverage combinations की approval शीट। वास्तविक approved rates भरने से पहले DB में कोई fare rule न जोड़ें।

## मौजूदा ऐप में setup कहाँ है
- Admin Panel → Service Area Management: Pending Terrain filter, locality search, district group selection, individual edit और confirmation-protected bulk Hilly/Plain save उपलब्ध हैं।
- Admin Panel → Fare Management: 10-slot coverage matrix, missing/inactive status, add/edit/activate/deactivate fare rule उपलब्ध हैं।
- Backend secure RPCs: `admin_save_service_area`, `admin_bulk_set_service_area_terrain`, `admin_save_fare_rule`, `admin_list_fare_rules`।
- DB grants: इन admin RPCs पर anon execute false और authenticated execute true; RPC अंदर permission checks करता है।

## सुरक्षा / निर्णय नियम
- इस v126 में कोई live DB value नहीं बदली गई।
- कोई locality terrain अनुमान से assign नहीं किया गया।
- कोई fare amount अनुमान से insert नहीं किया गया।
- Fare rule के पाँच categories app में lowercase booking identifiers हैं: scooter, bike, car, auto, taxi.
- Auto केवल उन localities में customer के लिए उपलब्ध होना चाहिए जहाँ `local_auto_enabled=true` है।
- Terrain और rates की पुष्टि के बाद ही approved admin account से मौजूदा app UI/RPC के जरिए save करें।

## अगला क्रम
1. CSV में 91 localities का terrain confirm करें।
2. Confirmed entries को Admin Service Area screen में save करें और readiness refresh करें।
3. 10 fare combinations के वास्तविक rates approve करें।
4. Admin Fare Management में rules save करें और 10/10 coverage verify करें।
5. Driver/Vehicle onboarding और taxi end-to-end tests के बाद launch readiness जाँचें।

यह documentation/checklist-only update है; APK build या live configuration change नहीं।

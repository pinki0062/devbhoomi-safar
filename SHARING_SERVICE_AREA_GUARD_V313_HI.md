# Devbhoomi Safar v313 — Sharing Service Area Guard

- Android versionCode: 313
- Android package: `com.devboomisafar.app`
- Live Supabase migration: `sharing_trip_service_area_guard_v313`
- Sharing trip publish/update पर Pickup और Destination दोनों का Admin की Active `service_areas` सूची में मिलना आवश्यक है।
- Pickup का service area id, district और locality database trigger से सेट होते हैं।
- Existing RTO fare, approved vehicle, two-hour departure guard और fare cutoff logic को बदला नहीं गया।

## सीमा / टेस्ट स्थिति
- यह locality allowlist है, GPS polygon geofence नहीं।
- Shared trip के intermediate stops अभी supported नहीं हैं।
- Android पर Google Maps, GPS, OTP, Personal/Sharing end-to-end tests अभी बाकी हैं।
- APK build इस ZIP से नहीं किया गया है।

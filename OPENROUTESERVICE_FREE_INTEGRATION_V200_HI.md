# Devbhoomi Safar — OpenRouteService Free Route Integration v201

## क्या बदला
- Supabase Edge Function `google-maps-proxy` को OpenRouteService Directions API पर स्विच किया गया।
- Server secret का नाम `ORS_API_KEY` है; key mobile app या source code में नहीं रखी गई।
- Pickup, Drop और अधिकतम 8 intermediate Stops के लिए server-side geocoding और driving route calculation जोड़ा गया।
- Route distance और duration ORS response से आते हैं; taxi booking creation अभी भी authenticated Supabase session और existing server-only RPC के जरिए होती है।
- Device geocoder से location suggestions का free fallback जोड़ा गया; typed addresses का final server geocoding ORS से होता है।
- Edge Function `google-maps-proxy` version 8 deployed, `verify_jwt=true`.

## सीमाएँ और सावधानियाँ
- Google Places Autocomplete/Place Details इस free ORS setup में उपलब्ध नहीं हैं। App में location suggestions device geocoder से मिलती हैं; कुछ Android devices/addresses पर परिणाम अलग हो सकते हैं।
- ORS Free quota सीमित है। Account dashboard में Directions/Geocoding quotas मॉनिटर करें।
- वास्तविक Android end-to-end test अभी बाकी है। Deployment success route API की live success का प्रमाण नहीं है।
- पहाड़ी रास्तों के लिए ORS route distance को वास्तविक स्थानीय सड़क/प्रशासनिक प्रतिबंधों के विरुद्ध जाँचना होगा; रात की hill-driving policy अलग से लागू रहेगी।

## Android test
1. Expo Snack/Android app में v201 source import/update करें।
2. Customer login करें और Outstation Personal चुनें।
3. Pickup, Drop और 1–2 Stops भरें; route estimate चलाएँ।
4. Distance और duration दिखने पर पहले estimate test पूरा करें; वास्तविक booking केवल परीक्षण के लिए न बनाएं जब तक booking rules और test account सुनिश्चित न हों।
5. गलत/अधूरे address पर साफ error आना चाहिए।
6. ORS quota dashboard में usage जाँचें।

## v201 mobile UI compatibility fix
- App route-provider gate now accepts `openrouteservice`, matching the deployed Edge Function response.
- Route button, status copy, and booking validation messages now refer to OpenRouteService rather than Google Maps.
- This prevents the app from calculating a valid ORS route and then rejecting it due to the old `google_routes` marker.

# Devbhoomi Safar — v214 Route Geometry Normalization

## सुधार
- Supabase Edge Function के वास्तविक response field `routeGeometry` को पढ़ा जाता है (पहले client गलत `geometry` field देख रहा था)।
- Google Routes के encoded polyline को `{ latitude, longitude }` points में decode किया जाता है।
- OpenRouteService GeoJSON `[longitude, latitude]` coordinates को उसी common point format में बदला जाता है।
- `App.js` पहले से `route.routeGeometry` को form state में सहेजता है, इसलिए अब दोनों providers से normalized route points वहाँ पहुँच सकते हैं।

## अभी बाकी
- स्क्रीन पर embedded map और road polyline renderer अभी शामिल नहीं है।
- Expo SDK 56 के लिए map renderer dependency version registry से verify नहीं हो पाया; इसलिए कोई नया native package अनुमान से नहीं जोड़ा गया।
- Device test और APK build नहीं किए गए।

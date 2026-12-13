# Devbhoomi Safar – Route Geometry Update v209

इस अपडेट में `google-maps-proxy` के route response में route geometry जोड़ी गई है:
- Google Routes से encoded polyline लौटाई जाती है, जब Google Routes सफल हो।
- OpenRouteService से GeoJSON coordinates लौटाए जाते हैं, जब ORS fallback चलता है।
- `src/services/maps.js` अब route geometry को response में सुरक्षित रखता है।

## अभी बाकी काम
- React Native MapView dependency और Android native configuration जोड़ना/जाँचना।
- Taxi booking स्क्रीन पर map render करना और Pickup/Drop/Stops बदलने पर route अपने-आप refresh करना।
- मैनुअल route-calculation button हटाना।
- Supabase में `ORS_API_KEY` secret मौजूद है या नहीं, deploy के बाद route test से सत्यापित करना।

यह ZIP APK नहीं है और Edge Function बदलाव को Supabase में deploy नहीं करता। पुराने संस्करण सुरक्षित रखे गए हैं।

# Devbhoomi Safar — v218 source update

इस अपडेट में मौजूदा v217 प्रोजेक्ट को आगे बढ़ाया गया है; नया ऐप नहीं बनाया गया।

## Taxi Booking
- Customer के लिए Scooter, Bike, Car, Auto और Taxi vehicle picker.
- Pickup GPS + editable address; Drop और Stops के लिए search suggestions.
- Google Places उपलब्ध न होने पर device geocoder fallback.
- Outstation / Personal में अधिकतम 2 Stops; क्रम बदलने पर route फिर से calculate.
- Server से pre-booking fare estimate; final booking पर server quote फिर से.
- Keyboard focus पर form auto-scroll.
- Android native map में Pickup, Stops, Drop markers और server-returned road route Polyline.

## Android Map setup आवश्यक
- `react-native-maps` 1.27.2 Expo SDK 56 के official bundled native module list से लिया गया है.
- Google Maps Android SDK enable करें और अलग Android-restricted API key बनाएँ.
- Key को EAS environment secret `GOOGLE_MAPS_ANDROID_API_KEY` के रूप में सेट करें. Package `com.devbhoomisafar.app` और EAS signing SHA-1 से restrict करें.
- Google Maps Platform billing आवश्यक है. Supabase server key को APK में उपयोग न करें.
- बिना valid key के native map tiles load होने की पुष्टि नहीं की जा सकती.

## जाँच
- App.js JSX parse, Edge Function TypeScript parse, package/app/eas JSON parse और map package lock structural checks पास.
- npm registry DNS अभी उपलब्ध नहीं है; full npm install, native Android compile, EAS build और physical-device test नहीं हुए.
- इसलिए इस source update को अभी device-tested / release-ready न मानें.

विस्तृत तकनीकी रिपोर्ट: `MAP_ROUTE_RENDERER_V218_HI.md`.

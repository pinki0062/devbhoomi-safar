# Devbhoomi Safar v44 – Sharing Taxi और Hotel Location Flow

## इस version में
- Driver के Sharing Taxi publish form में Pickup/Drop Google Places selection से मिले latitude, longitude और Place ID को backend RPC तक भेजा जाता है।
- `shared_taxi_trips` में pickup/drop coordinates और Place ID के columns जोड़े गए।
- Customer Hotel search में चुने हुए map point से उपलब्ध hotels की दूरी (straight-line estimate) निकाली जाती है और coordinates वाले hotels को निकटता के क्रम में दिखाया जाता है।
- जिन पुराने hotels में coordinates उपलब्ध नहीं हैं, उनके लिए text/address match fallback रखा गया है। यह exact driving distance नहीं है।

## Database
Migration `sharing_trip_location_columns_v44` सफलतापूर्वक लागू हुई। छह location columns की मौजूदगी verify की गई।

## सीमाएँ
- Google Places live suggestions के लिए `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` और Google Cloud में Places API enable होना जरूरी है।
- Hotel distance अभी straight-line distance है, Google driving route distance नहीं।
- पुराने hotels में coordinates नहीं हैं तो उन्हें name/address matching से दिखाया जा सकता है; सटीक nearby ranking के लिए Hotel Owner को map suggestion select करके location update करनी होगी।
- Android/device testing अभी नहीं हुई; user के निर्देशानुसार अंतिम चरण में होगी।

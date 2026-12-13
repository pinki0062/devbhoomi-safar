# Devbhoomi Safar v43 – Location & Sharing Taxi

## बदलाव
- Sharing Taxi trip creation अब pickup/drop latitude-longitude और Google Place ID स्वीकार कर database में save करता है।
- पुराना 6-argument `create_sharing_trip` RPC execute access बंद किया गया; नया 12-argument version authenticated users के लिए है और पहले जैसी driver approval, online, vehicle capacity और 2-hour validation रखता है।
- Driver app service अब selected pickup/drop location metadata RPC को भेजती है।
- Customer Hotel listing screen में Google Places address input जोड़ा; अभी matching hotel name/address text के आधार पर है, radius/distance-based search नहीं।
- Google Places live suggestions के लिए `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` और संबंधित Google APIs + billing आवश्यक हैं।

## सीमाएँ / अगला काम
- Sharing trip create screen में coordinates/Place ID form से capture होकर भेजे जाने की UI wiring अभी बाकी है।
- Hotel customer search अभी geospatial radius search नहीं है; hotel coordinates के आधार पर nearby sort/filter अगला चरण है।
- Google API key उपलब्ध न होने से live Places/Maps calls verify नहीं की गईं।
- Android/mobile testing अंतिम चरण में होगी।

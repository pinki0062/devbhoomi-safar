# Devbhoomi Safar v42 — Booking Location Coordinates

## इस संस्करण में
- Taxi bookings में pickup/drop latitude, longitude और Google Place ID के लिए database columns जोड़े गए।
- Parcel bookings में यही location metadata dedicated columns में save होता है; parcel description JSON में duplicate location data नहीं रखा जाता।
- Hotel owner registration में selected address के latitude, longitude और Place ID save होते हैं।
- Taxi route lookup selected Places coordinates को प्राथमिकता देता है; coordinates न हों तो address geocoding fallback रहता है।
- Existing manual address entry उपलब्ध है। Google Places live suggestions के लिए `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` और Google Cloud में Places API तथा Directions API configuration आवश्यक है।

## Backend सुरक्षा
- Taxi booking RPC का नया signature location metadata स्वीकार करता है और पुराने signature की execute permission हटा दी गई है।
- Existing fare calculation, service-area checks, Auto restrictions और booking event audit flow सुरक्षित रखे गए हैं।
- Parcel metadata columns nullable हैं, ताकि पुराने records और manual address flow काम करते रहें।

## परीक्षण स्थिति
- `node --check App.js`
- `node --check src/services/backend.js`
- `node --check src/services/maps.js`
- Supabase migration सफल। Android runtime, Expo bundle और end-to-end device tests अभी बाकी हैं; इन्हें अंतिम चरण में किया जाएगा।

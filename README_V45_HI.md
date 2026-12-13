# Devbhoomi Safar v45 – Hotel Owner Location Update

## इस version में
- Hotel Owner panel में `होटल का पता बदलें / Update Hotel Address` विकल्प जोड़ा।
- Owner अपना होटल चुनकर existing address edit कर सकता है।
- Address field साझा Google Places suggestion component का उपयोग करती है; चुने गए स्थान का latitude, longitude और Place ID सेव होते हैं।
- `update_my_hotel_location` Supabase RPC केवल current owner के hotel को update करती है, coordinates validate करती है और audit log लिखती है।
- होटल का पुराना booking/photo/room workflow यथावत रखा गया है।

## जरूरी सीमाएँ
- Live Google Places suggestions के लिए Google Cloud में Places API enable, billing और `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` configuration आवश्यक है।
- API key न होने पर manual address input उपलब्ध है; इससे Google suggestions की live availability प्रमाणित नहीं होती।
- Android device testing अभी नहीं हुई है।

## Validation
- `node --check App.js`
- `node --check src/services/backend.js`
- ZIP integrity check

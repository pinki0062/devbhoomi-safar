# Devbhoomi Safar — Taxi GPS & Maps Integration v32

## इस संस्करण में
- Expo SDK 56 के अनुरूप `expo-location` dependency जोड़ी गई (`~56.0.26`)।
- Android foreground location permission और हिंदी permission explanation जोड़ी गई; background tracking नहीं है।
- Taxi Local / Personal / Outstation screens पर GPS से वर्तमान pickup address भरने का विकल्प जोड़ा।
- GPS permission deny होने, address reverse-geocode न होने और location error के लिए स्पष्ट error handling है।
- Google Directions API से pickup/drop की driving route distance और duration निकालने का helper जोड़ा।
- Route distance मिलने पर `distance_km` अपने आप भरता है और उसी दूरी से मौजूदा server-side fare quote माँगा जाता है।
- API key source code में नहीं रखी गई; `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` environment variable से पढ़ी जाती है।

## Maps API configure करना
1. Google Cloud project में billing enable करें।
2. Geocoding API और Directions API enable करें।
3. `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` नाम का environment variable सेट करें।
4. API key को केवल आवश्यक APIs तक restrict करें और production Android app के package name / signing certificate के अनुसार app restriction लगाएँ।
5. Expo project restart/rebuild करें ताकि environment variable bundle में आए।

इस ZIP में कोई Google API key या secret शामिल नहीं है। जब key configure नहीं होगी, GPS pickup address फिर भी काम कर सकता है, लेकिन Google route distance button साफ संदेश देगा और manually entered distance केवल provisional रहेगी।

## सुरक्षा और सीमाएँ
- Location केवल user के button दबाने पर foreground में ली जाती है; background tracking नहीं है।
- GPS pickup address customer को edit करने योग्य है।
- Route distance Google Directions response से आती है, पर fare अभी booking row में trusted server-side snapshot के रूप में persist नहीं होता। इसे final payable fare न मानें।
- API key app bundle में public हो सकती है; इसे server secret न समझें। API restrictions और quota limits अनिवार्य हैं।
- Supabase schema इस संस्करण में नहीं बदला। पिछली जाँच में 91 active service areas थे और सभी का `area_type` NULL था; Admin को इन्हें Hilly/Plain classify करना होगा, वरना fare quote उपलब्ध नहीं होगा।

## जाँच
- `src/services/maps.js` और `src/services/backend.js` पर Node syntax check पास।
- `package.json` और `app.json` JSON parse पास।
- `App.js` JSX parser validation अलग से दर्ज की जाएगी।
- Full Expo build / Android device test अभी नहीं हुआ; environment में `node_modules` उपलब्ध नहीं थे।

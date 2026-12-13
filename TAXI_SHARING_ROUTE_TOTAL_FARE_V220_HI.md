# Devbhoomi Safar v220 — Taxi Sharing Route Fare Update

तैयारी तारीख: 05 दिसंबर 2026  
आधार: v219 Full Root Source  
Android package: `com.devbhoomisafar.app`  
Android versionCode: `220`

## लागू टैक्सी संरचना

1. **लोकल टैक्सी** अलग सेवा रहेगी।
2. **आउटस्टेशन टैक्सी** खोलने पर दो विकल्प आएँगे: **पर्सनल** और **शेयरिंग**।
3. **पर्सनल टैक्सी:** Admin के स्वीकृत रूट का पूरा फिक्स किराया पूरी गाड़ी का किराया होगा; यात्रियों की संख्या से नहीं बँटेगा।
4. **शेयरिंग टैक्सी:** ड्राइवर प्रति सीट किराया नहीं, पूरी गाड़ी का कुल रूट किराया दर्ज करेगा।
5. शेयरिंग का किराया गाड़ी के निर्धारित प्रस्थान समय तक confirmed बुक सीटों की संख्या से बाँटा जाएगा। प्रस्थान समय पर नई सीट बुकिंग बंद होगी और किराया लॉक होगा।

## उदाहरण

| कुल रूट किराया | गाड़ी क्षमता | cutoff तक confirmed सीटें | प्रति सीट अंतिम किराया |
|---:|---:|---:|---:|
| ₹2,800 | 7 | 7 | ₹400 |
| ₹2,800 | 7 | 5 | ₹560 |

इसलिए ₹2,800 की 7-सीटर गाड़ी में अगर 10:00 बजे निर्धारित प्रस्थान/cutoff तक 5 सीटें confirmed हैं, तो प्रति व्यक्ति किराया ₹560 होगा, ₹400 नहीं।

## समय और बुकिंग

- ड्राइवर को Sharing Trip कम से कम 2 घंटे पहले प्रकाशित करनी होगी (मौजूदा सुरक्षा guard बरकरार)।
- ग्राहक निर्धारित प्रस्थान समय तक सीट बुक कर सकता है। प्रस्थान समय के बाद बुकिंग सर्वर पर अस्वीकार होगी।
- cutoff से पहले दिखाई गई booking amount provisional है। cutoff पर confirmed seats की संख्या से सभी confirmed booking amounts पुनर्गणित होंगे।
- `pg_cron` हर मिनट due trips को finalize करता है; booking RPC खुद भी cutoff जाँचता है। इसलिए cutoff के बाद बुकिंग बंद होने का नियम database में enforce है।
- रुपये के पैसे (paise) की rounding में सभी confirmed booking amounts का कुल योग route total के बराबर रखने के लिए अंतिम allocation cumulative rounding से किया गया है।
- पुराने sharing trips को पुराने fare-per-seat हिसाब के साथ locked/ऐतिहासिक रखा गया है; उन पर नया formula retroactively लागू नहीं किया गया।

## कोड और डेटाबेस परिवर्तन

- `App.js`: Sharing trip publish form अब `total_route_fare` लेता है; customer और driver screens पर कुल रूट किराया, confirmed seats और cutoff/final fare स्थिति दिखाई जाती है।
- `src/services/backend.js`: `create_sharing_trip` RPC को `p_total_route_fare` भेजता है।
- `supabase/migrations/20261205_sharing_route_total_fare_cutoff_v220.sql`: total route fare, cutoff, fare lock, confirmed seat count, atomic booking validation, fare reallocation और scheduled finalization.
- Supabase migration `sharing_route_total_fare_cutoff_v220` सफलतापूर्वक apply हुई।
- Supabase cron job `devbhoomi-sharing-fare-cutoff-v220` active है (`* * * * *`).
- Android `versionCode` 220 किया गया; package ID और EAS project ID सुरक्षित रखे गए।

## सत्यापन

- JavaScript syntax checks: `backend.js`, `maps.js`, `supabase.js`, `app.config.js`, `index.js` पास।
- TypeScript transpile syntax check of JSX in `App.js`: पास।
- गणितीय checks: ₹2,800 ÷ 7 = ₹400; ₹2,800 ÷ 5 = ₹560।
- Live database schema/functions और cron job मौजूद होने की जाँच की गई।
- Supabase Security Advisor में पहले से मौजूद RLS/function warnings बने हुए हैं; इस बदलाव में unrelated policies/functions को अंधाधुंध नहीं बदला गया।

## अभी APK final क्यों नहीं है

इस runtime में `node_modules` मौजूद नहीं थे। `npm ci` चलाने की कोशिश npm registry DNS/network failure (`EAI_AGAIN`) के कारण dependencies डाउनलोड नहीं कर सकी। EAS CLI और EAS authentication token भी उपलब्ध नहीं हैं। इसलिए Android native build चलाकर APK, install test या device runtime test करना संभव नहीं हुआ। **इस ZIP को v220 source package समझें, APK नहीं।** v219 APK को v220 नाम देकर देना गलत होगा।

## Release gate

v220 APK तभी final माना जाएगा जब dependencies install हों, EAS Android preview build सफल हो, APK package/versionCode verify हो, और Android device पर OTP, Local Taxi, Outstation Personal, Sharing cutoff/fare, route, driver approval, cancellation तथा hotel/tour/parcel smoke tests pass हों।

# Devbhoomi Safar v128 — Customer Tourism Explorer

## उद्देश्य
Customer Panel में गढ़वाल और कुमाऊँ के प्रकाशित पर्यटन स्थलों को खोजने और देखने की सुविधा देना। Taxi Service Areas और Tour Packages को अलग रखा गया है।

## Customer सुविधाएँ
- Customer Panel में नया `पर्यटन स्थल खोजें / Explore Destinations` विकल्प।
- Published destinations Supabase की `public.tourism_destinations` table से पढ़े जाते हैं।
- नाम, जिला, locality और description में text search।
- गढ़वाल / कुमाऊँ मंडल फ़िल्टर।
- उत्तराखंड के सभी 13 जिलों का फ़िल्टर।
- मंदिर, धार्मिक स्थल, झील, झरना, ट्रेक, ग्लेशियर, घाटी, वन्यजीव, ऐतिहासिक स्थल, गाँव, viewpoint और adventure श्रेणी फ़िल्टर।
- Destination detail में विवरण, ऊँचाई, सड़क पहुँच और ट्रेक दूरी।
- Google Maps में जगह खोलने का विकल्प; coordinates न होने पर नाम और जिले से Maps search।
- Refresh button से नवीनतम published list लोड होती है।

## Backend
- `getPublishedTourismDestinations()` केवल `status='published'` रिकॉर्ड पढ़ता है।
- Public SELECT के लिए RLS policy लागू है। Admin का अलग permission-based access `tourism_management` से नियंत्रित है।
- कोई taxi fare, booking, hotel inventory या tour-package workflow बदला नहीं गया।

## शुरुआती डेटा
- सेम मुखेम नागराज मंदिर — टिहरी गढ़वाल, गढ़वाल, Hilly, Temple — प्रकाशित।
- अभी Tourism Destinations catalog में एक ही verified seed record है। शेष स्थलों को Admin द्वारा स्रोत/विवरण जाँचकर जोड़ा और प्रकाशित किया जाना है।

## परीक्षण
- App.js JSX parse: सफल (0 parse diagnostics)।
- backend.js Node syntax check: सफल।
- Supabase v127 migration पहले से लागू; table में published destination मौजूद।
- Android APK / Expo device runtime test अभी नहीं किया गया।

## अगला चरण
1. 13 जिलों की verified master list और duplicate check।
2. Admin Operator को जरूरत के अनुसार `tourism_management` permission देना।
3. प्रत्येक स्थल के coordinates, photo, source, road access और seasonal advisories सत्यापित करना।
4. Expo app run करके Android और Web पर UI test; फिर APK build।

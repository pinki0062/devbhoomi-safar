# Devbhoomi Safar – Admin Tourism Bulk Import v134

## उद्देश्य
Admin के मौजूदा Tourism Destinations पेज से 13 जिलों के 61 curated records को Supabase `public.tourism_destinations` में केवल `draft` रूप में जोड़ना।

## सुरक्षा
- कोई SQL editor/service-role key या RLS bypass इस्तेमाल नहीं होता।
- मोबाइल ऐप के signed-in Supabase session से सामान्य table `upsert` चलता है।
- `tourism_destinations_admin_insert` RLS policy को `private.admin_has_permission('tourism_management')` अनुमति जाँचनी है।
- Owner या `tourism_management` अनुमति वाले Operator ही Admin menu से यह पेज खोल सकते हैं।
- RLS policy अंतिम सुरक्षा है; UI visibility को सुरक्षा का विकल्प नहीं माना गया है।
- हर record का `status` जबरन `draft` रखा जाता है; JSON में status परिवर्तन से publish नहीं होगा।
- `created_by` वर्तमान authenticated user id से सेट होता है।
- Unique key `(district, slug)` पर `ignoreDuplicates` है। पहले से मौजूद रिकॉर्ड overwrite/update नहीं होंगे।
- 15 records के batches में insert/upsert होता है; किसी batch पर RLS/validation/network error आए तो प्रक्रिया रुकती है और त्रुटि दिखाई जाती है। पहले सफल हुए batches बने रह सकते हैं; दोबारा चलाने पर duplicates skip होंगे।

## डेटा सत्यापन
- 61 records
- Garhwal: 34; Kumaon: 27
- 13 जिलों का कवरेज
- सभी categories मौजूदा DB check constraint के अनुरूप हैं। पुरानी `temple` category को वैध `religious` में map किया गया है।
- सभी नए records में status draft है।
- Coordinates, altitude, road access और trek distance अज्ञात होने पर null हैं; अनुमान नहीं जोड़ा गया।

## उपयोग
1. App में Admin के रूप में लॉगिन करें।
2. Admin → Tourism Destinations खोलें।
3. “61 Draft पर्यटन स्थल Import करें” चुनें।
4. पुष्टि करें।
5. परिणाम में total / inserted / skipped संख्या देखें।
6. सूची में प्रत्येक स्थल की जाँच करें। केवल सत्यापित रिकॉर्ड को अलग से Edit करके Admin publish करे।

## सीमाएँ
- इस v134 code package में कोई Supabase database write नहीं किया गया है। Import बटन ऐप से चलाने पर ही होगा और RLS permission जरूरी है।
- वास्तविक Android runtime/device test और APK build अभी नहीं हुआ है।
- Import 61 प्रारंभिक curated records का draft seed है; यह सभी पर्यटन स्थलों की पूर्ण सरकारी प्रमाणित सूची नहीं है।

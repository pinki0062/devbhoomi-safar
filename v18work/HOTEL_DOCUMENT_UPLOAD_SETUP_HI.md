# होटल दस्तावेज़ अपलोड — Setup

1. Expo project dependencies install करें (`npx expo install`).
2. Supabase Storage में private `hotel-documents` bucket उपलब्ध होना चाहिए।
3. `hotel_documents` table और owner insert/select policies पहले से मौजूद होने चाहिए।
4. Admin review के लिए `20261130_admin_hotel_media_review.sql` migration authenticated Admin account से लागू करें।
5. Android पर Hotel Owner Panel > होटल के दस्तावेज़ खोलें, होटल चुनें, document type लिखें और PDF/JPG/PNG/WEBP (10 MB तक) चुनें।
6. Upload के बाद दस्तावेज़ Pending review में रहेगा; Admin approval के बिना verified न मानें।

नोट: इस पैकेज में live Supabase migration run या Android device upload test नहीं किया गया है।

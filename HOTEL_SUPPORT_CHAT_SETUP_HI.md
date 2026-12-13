# होटल मालिक और Admin Chat सेटअप

1. Supabase Dashboard → SQL Editor खोलें।
2. `supabase/migrations/20261130_hotel_support_chat.sql` की पूरी SQL चलाएँ।
3. सुनिश्चित करें कि Admin के लिए `admin_accounts` में `active = true` है और Hotel Owner का `hotels.owner_id` उसके लॉगिन user से मेल खाता है।
4. Expo project में dependencies पहले से `expo-document-picker` और `expo-image-picker` के साथ मौजूद हैं।
5. Hotel Owner Panel → Support Chat से होटल चुनकर संदेश भेज सकता है। Admin Panel → Support Chat में बातचीत दिखाई देगी।
6. Text, photo, PDF और सामान्य document attachments अधिकतम 10 MB तक भेजे जा सकते हैं।

महत्वपूर्ण: यह schema `admin_accounts(user_id, active)` और `hotels(id, owner_id)` पर निर्भर है। SQL चलाने से पहले अपने मौजूदा schema में इन columns की पुष्टि करें। Live database पर migration और Android upload का परीक्षण करना बाकी है।

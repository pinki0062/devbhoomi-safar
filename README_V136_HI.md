# Devbhoomi Safar v136 – Hill Driving Time Validation Fix

v136 में v135 के Admin Hill Driving Time feature को बरकरार रखते हुए Supabase RPC validation मजबूत की गई है।

- `p_area_type` NULL होने पर अब RPC स्पष्ट रूप से request reject करती है।
- Admin permission check, audit logging, per-locality time configuration और booking/trip database triggers यथावत हैं।
- RPC `anon`/`PUBLIC` के लिए बंद और authenticated users के लिए उपलब्ध है; बदलाव के लिए `service_area_management` permission जरूरी है।
- v135 के सभी मौजूदा features और screens सुरक्षित रखे गए हैं।

यह source ZIP है, APK नहीं। Expo/Snack में अपडेट के बाद Android पर वास्तविक UI और booking-flow परीक्षण अभी बाकी है।

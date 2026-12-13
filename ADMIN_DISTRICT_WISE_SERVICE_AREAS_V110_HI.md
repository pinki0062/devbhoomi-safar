# Devbhoomi Safar v110 — District-wise Service Area Review

## उद्देश्य
Admin के Service Area Management में मौजूदा Active/Inactive Service Areas को District-wise समूह में दिखाना, ताकि Uttarakhand के 91 क्षेत्रों का terrain review व्यवस्थित हो सके।

## बदलाव
- जिला-वार Active locality count दिखता है।
- हर जिले में Hilly, Plain, terrain confirmation pending और Inactive counts दिखते हैं।
- Admin एक जिले के सभी Active क्षेत्रों को bulk selection में जोड़ या हटा सकता है।
- जिला चयन केवल selection करता है; यह Hilly/Plain classification अपने-आप लागू नहीं करता।
- प्रत्येक locality के लिए अलग Edit/Terrain control और अलग save action कायम है।
- मौजूदा bulk Hilly/Plain actions केवल Admin द्वारा स्पष्ट रूप से चयनित IDs पर ही काम करते हैं।
- कोई terrain data अनुमान से नहीं भरा गया।

## Live Supabase snapshot (2026-11-30)
91 Active service areas; 13 districts. सभी 91 क्षेत्रों का `area_type` अभी NULL है। किसी locality को इस migration/update में Hilly या Plain नहीं किया गया।

District-wise active locality counts:
- अल्मोड़ा 7
- उत्तरकाशी 7
- ऊधम सिंह नगर 6
- चंपावत 5
- चमोली 11
- टिहरी गढ़वाल 7
- देहरादून 7
- नैनीताल 9
- पिथौरागढ़ 6
- पौड़ी गढ़वाल 6
- बागेश्वर 6
- रुद्रप्रयाग 8
- हरिद्वार 6

## सुरक्षा / व्यवहार
- कोई नया Supabase schema या policy परिवर्तन आवश्यक नहीं था; मौजूदा `admin_list_service_areas`, `admin_bulk_set_service_area_terrain`, `admin_save_service_area` functions उपयोग होते हैं।
- Existing server-side `service_area_management` permission enforcement बरकरार है।
- Driver matching और fare quote logic नहीं बदला।
- Expo source ZIP अपडेट हुआ; Snack पर स्वतः publish नहीं हुआ।

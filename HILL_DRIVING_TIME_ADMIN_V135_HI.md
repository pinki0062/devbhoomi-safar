# Devbhoomi Safar v135 – Hill Driving Time Admin

## क्या जोड़ा गया
- Admin के मौजूदा **Service Area Management** पेज में प्रत्येक Active Hilly locality के लिए अलग Morning Start और Night Close समय के इनपुट जोड़े गए।
- समय `HH:MM` और `Asia/Kolkata` (IST) के अनुसार है।
- सुबह का समय रात के बंद होने के समय से पहले होना आवश्यक है। दोनों समय अनिवार्य हैं।
- Hill time save करने के बाद Admin screen Supabase से Service Areas दोबारा लोड करती है।
- Taxi Setup Readiness में Hilly areas के configured और pending time का count दिखता है।
- Backend में `admin_set_hill_driving_window` RPC जोड़ा गया। यह `service_area_management` permission जाँचता है, इसलिए Admin Owner और अनुमति प्राप्त Operator ही बदलाव कर सकते हैं।
- हर बदलाव `audit_logs` में दर्ज होता है। Plain क्षेत्र चुनने पर Hill-only समय साफ कर दिया जाता है।

## Booking safety
- मौजूदा database triggers `bookings` और `shared_taxi_trips` पर पहले से जुड़े हुए हैं।
- Hilly locality में समय निर्धारित न होने पर Taxi booking और Sharing trip publish नहीं होंगे।
- समय से पहले या Night Close समय पर/उसके बाद यात्रा निर्धारित करने पर database request रोक देगा।
- Plain areas पर hill-specific night window लागू नहीं होती।

## Admin में कहाँ मिलेगा
Admin Panel → Service Area Management → संबंधित जिले/क्षेत्र का कार्ड → Morning Start / Night Close → **Hill Driving Time सेव करें**.

## ध्यान दें
इस release ने किसी Hill locality के लिए समय का अनुमान नहीं लगाया है। समय Admin को स्थानीय सड़क/प्रशासनिक नियमों की पुष्टि के बाद स्वयं सेट करना है।

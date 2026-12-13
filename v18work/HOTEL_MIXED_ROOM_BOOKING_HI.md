# Mixed Room Booking — स्थिति और जाँच

## इस अपडेट में
- Customer hotel booking screen में एक ही होटल के कई active room types cart में जोड़े जा सकते हैं।
- एक ही room type को दोबारा चुनने पर quantity बढ़ती है; + / − से मात्रा बदली जा सकती है और item हटाया जा सकता है।
- Booking submit पर सभी चयनित rooms `items` array के रूप में मौजूदा `create_hotel_booking` RPC को भेजे जाते हैं।
- मौजूदा server-side booking function को बदला नहीं गया है; inventory/seat availability का authoritative निर्णय backend पर ही रहना चाहिए।

## अभी verify होना बाकी
1. Database में `create_hotel_booking` function mixed `p_items` स्वीकार करता है और प्रत्येक item पर inventory lock/check करता है।
2. अलग-अलग room types के लिए guest allocation और total guests का नियम database function से मेल खाता है।
3. Android/Expo पर mixed room booking end-to-end सफल होती है।
4. दो ग्राहकों की एक साथ booking में inventory oversell नहीं होता।

## महत्वपूर्ण
यह source-code integration है, live Supabase या Android end-to-end test का प्रमाण नहीं। यदि deployed RPC केवल एक room item संभालता है, तो matching SQL migration और database test आवश्यक होगा।

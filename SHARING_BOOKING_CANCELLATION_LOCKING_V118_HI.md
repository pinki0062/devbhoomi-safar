# Devbhoomi Safar v118 — Sharing Taxi Cancellation & Notification Safety

## लागू बदलाव
- Customer cancellation अब पहले Sharing Trip row lock करती है, फिर Booking row lock करती है। Driver trip cancellation भी Trip पहले और Bookings बाद में lock करती है; इससे विपरीत lock order से होने वाले deadlock का जोखिम घटता है।
- Customer केवल अपनी confirmed booking cancel कर सकता है। Trip scheduled हो और departure भविष्य में हो तभी cancellation स्वीकार होगी।
- Seat release केवल confirmed से cancelled के सफल बदलाव के बाद होता है; repeated cancellation से सीटें दोबारा release नहीं होंगी।
- Driver cancellation पर Trip status update पहले होता है ताकि मौजूदा notification trigger सभी confirmed passengers को सूचना दे सके; उसके बाद confirmed bookings cancelled होती हैं।
- Driver cancellation audit metadata में cancelled booking और seats की संख्या दर्ज होती है।
- RPC execute permission केवल authenticated role को है; anon/public access revoke है।

## सीमाएँ / परीक्षण
- Supabase migration सफलतापूर्वक लागू हुई।
- वास्तविक Sharing Taxi trips/bookings अभी शून्य हैं; इसलिए live passenger/driver end-to-end cancellation test नहीं किया गया।
- Refund/payment reversal नहीं जोड़ा गया, क्योंकि मौजूदा Sharing Taxi booking flow में payment gateway/refund state जुड़ी हुई नहीं है।
- मौजूदा notifications trigger को बरकरार रखा गया है; कोई notification provider delivery guarantee नहीं की गई।

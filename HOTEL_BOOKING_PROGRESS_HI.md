# होटल बुकिंग प्रगति — V11

## इस अपडेट में
- ग्राहक को approved hotel के साथ प्रत्येक active room type अलग चुनने का विकल्प दिया गया है। पहले होटल कार्ड दबाने पर पहला active room अपने-आप चुन जाता था।
- Booking submit से पहले check-in/check-out तारीख, तारीखों का क्रम, room quantity (1–10) और guest count (1–30) validate होते हैं।
- Booking अभी भी मौजूदा `create_hotel_booking` RPC से ही जाती है; ऐप सीधे room inventory नहीं बदलता।

## अभी पूरा नहीं
- अलग-अलग room types को एक ही booking में जोड़ने वाला mixed-room UI।
- तारीख के अनुसार वास्तविक availability calendar और server-side inventory/hold verification का integration test।
- Customer cancellation policy/refund flow का end-to-end परीक्षण।
- Payment gateway integration।

## जाँच की स्थिति
- `src/services/backend.js` पर `node --check` पास।
- ZIP integrity test पास होना चाहिए।
- App.js JSX parser इस container में उपलब्ध नहीं था; इसलिए JSX compile test नहीं किया गया।
- Supabase RPC और Android device पर runtime test नहीं किया गया।

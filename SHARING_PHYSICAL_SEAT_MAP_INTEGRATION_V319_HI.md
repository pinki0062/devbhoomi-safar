> **नोट:** यह v319 का ऐतिहासिक source note है। v320 का विस्तृत implementation और वर्तमान blockers `SHARING_PHYSICAL_SEAT_MAP_V320_HI.md` में हैं।

# Devbhoomi Safar v319 — Physical Seat Map Integration (Source Update)

## इस ZIP में source-level बदलाव
- `App.js` में पुराना केवल seat-count selector हटाकर वास्तविक seat-map loader जोड़ा।
- Seat map केवल `customer_get_sharing_trip_seat_map` RPC से प्राप्त seat records से बनेगा।
- उपलब्ध सीटें ही चुनने योग्य; pending/confirmed/parcel_reserved/closed जैसी अन्य स्थितियाँ disabled रहेंगी।
- चयनित seat codes `book_sharing_seat_numbers` RPC को भेजे जाते हैं; count-based booking fallback हटाया गया।
- Home Pickup branch में वही existing route distance और Home Pickup distance RPC flow रखा गया।
- Backend service में `getSharingTripSeatMap` wrapper जोड़ा।

## सुरक्षा/सीमा
- ZIP में customer seat-map RPC या Admin layout approval RPC की production-ready migration शामिल/लागू नहीं है। इसलिए जब तक database में reviewed RPC, RLS, grants, approved layout और trip snapshot उपलब्ध नहीं होंगे, UI स्पष्ट error दिखाएगा और booking नहीं करेगा।
- पुरानी v253 draft migration को production-ready नहीं माना गया। उसमें layout approval workflow, per-trip snapshot creation, explicit grants/read policy और cancellation/confirmed-seat release review अधूरा है।
- No fabricated seat layout, no count-based fallback, no automatic pass claim.

## Tests
- JavaScript syntax check और ZIP integrity check इस source package पर चलाए जाने हैं।
- Live Supabase migration, two-user concurrency, realtime seat refresh और Android device tests अभी NOT TESTED हैं।
- APK build नहीं किया गया।

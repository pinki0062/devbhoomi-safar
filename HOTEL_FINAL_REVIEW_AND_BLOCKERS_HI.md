# Hotel Module — अंतिम समीक्षा और शेष निर्भरताएँ

यह रिपोर्ट v14 ZIP के वास्तविक source files की जाँच पर आधारित है।

## इस build में मौजूद UI / service calls
- ग्राहक होटल सूची `getAvailableHotels()` से लोड करता है।
- ग्राहक multi-room cart बनाकर `create_hotel_booking` RPC को एक साथ `items` भेजता है।
- ग्राहक Booking History में `hotel_booking_groups` और `hotel_booking_items` पढ़ता है।
- ग्राहक cancellation पर `cancel_hotel_booking(p_group_id)` RPC call करता है।
- होटल मालिक date-based inventory पढ़ने/बदलने के लिए `getMyRoomInventory` और `owner_update_room_inventory` इस्तेमाल करता है।
- होटल फोटो और दस्तावेज़ review के लिए Admin UI तथा migrations मौजूद हैं।
- Hotel Owner ↔ Admin support chat के UI/service और migration मौजूद हैं।

## अभी सत्यापित नहीं / बाकी
1. `create_hotel_booking` की deployed SQL definition और transaction-level inventory locking इस ZIP की migrations में उपलब्ध नहीं है। Mixed-room payload भेजा जा रहा है, लेकिन database acceptance और overbooking protection live test नहीं हुए।
2. `cancel_hotel_booking(p_group_id)` की SQL definition इस ZIP की migrations में नहीं मिली। Ownership, allowed status transitions, inventory release और audit behavior इसलिए सत्यापित नहीं हैं।
3. `owner_update_room_inventory` की deployed SQL definition और booked inventory सीमा live database पर सत्यापित नहीं हुई।
4. Hotel photo/document/chat migrations को Supabase में चलाकर RLS और private Storage access का परीक्षण नहीं हुआ।
5. Android/Expo पर वास्तविक hotel search, multi-room booking, owner inventory, uploads और chat end-to-end परीक्षण बाकी है।
6. Payment gateway, refund provider और paid booking settlement जानबूझकर स्थगित हैं; इन्हें पूरे project के payment integration चरण में साथ जोड़ा जाएगा।

## सुरक्षा निर्णय
- Database schema अनुमान लगाकर cancellation या inventory SQL नहीं बनाया गया।
- App सीधे room inventory update नहीं करता; existing RPC/service route रखा गया है।
- UI cancellation confirmation के बाद server RPC call करता है; RPC definition के बिना cancellation को live/verified नहीं माना जाएगा।
- Cancellation acceptance को refund completion नहीं दिखाया जाता।

## जाँच का परिणाम
- `node --check src/services/backend.js`: पास।
- `node --check index.js`: पास।
- App.js JSX / Expo full build: इस environment में Expo dependencies/JSX compiler उपलब्ध नहीं, इसलिए pass घोषित नहीं।
- Supabase live test: नहीं किया गया।

## अगला आवश्यक तकनीकी इनपुट
Hotel booking tables (`hotel_booking_groups`, `hotel_booking_items`, `room_inventory`, `hotel_rooms`) की actual columns, constraints और deployed RPC definitions का read-only schema export चाहिए। इससे cancellation और booking SQL को सही schema के अनुसार पूरा किया जा सकेगा, बिना मौजूदा data structure का अनुमान लगाए।

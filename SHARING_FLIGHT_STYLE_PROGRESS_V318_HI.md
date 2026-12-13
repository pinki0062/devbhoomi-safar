# Devbhoomi Safar v318 — Sharing Taxi Search Progress

यह ZIP v317 source पर आधारित incremental update है। मौजूदा project structure, panels, Google Maps integration, Supabase configuration और अन्य features को preserve किया गया है।

## इस update में
- Android `versionCode`: 318; package ID `com.devboomisafar.app` बरकरार।
- Sharing search में प्रस्थान क्षेत्र + तारीख से trips खोजने का flow बदला। Drop अब वैकल्पिक filter है, इसलिए चुने हुए क्षेत्र/तारीख की अलग-अलग destinations वाली गाड़ियाँ भी सूची में आ सकती हैं।
- Time optional filter है; समय न देने पर चुनी तारीख की trips दिखाई जा सकती हैं।
- UI में स्पष्ट सूचना जोड़ी कि उपलब्ध सीटों की संख्या और वास्तविक physical seat-number map अलग चीजें हैं।
- `App.js` और `src/services/backend.js` पर `node --check` सफल। ZIP integrity check आवश्यक है।

## अभी अधूरा — इसे PASS न मानें
- Individual physical seat map (front/middle/rear positions) का live UI integration पूरा नहीं है।
- Admin-approved `vehicle_seat_layouts` की entry/approval screen और प्रति-trip immutable seat snapshot creation अभी पूरा नहीं है।
- `book_sharing_seat_numbers` वाली v253 SQL अभी DRAFT है; production पर apply नहीं की गई। इसमें explicit authenticated grants, read policy, trip creation snapshot, rejection/cancellation edge cases और security review बाकी हैं।
- Realtime seat-status refresh और simultaneous two-customer seat reservation का live Supabase concurrency test नहीं हुआ।
- इस update में Supabase migration deploy नहीं की गई और Android APK build/device test नहीं किया गया।

## Release gate
Individual seat booking को चालू/complete तभी मानें जब Admin seat layout setup, trip snapshot, secure read/write RPC + RLS, booking accept/reject/cancel seat synchronization, realtime refresh और two-device concurrency tests सभी PASS हों। APK अभी नहीं बनाना है।

# Devbhoomi Safar v183 — Tour Package Detail & Enquiry

## इस Checkpoint में बदलाव
- Customer Tour Package सूची में किसी पैकेज को चुनने पर अब सीधे booking submit नहीं होती; पहले Package Detail स्क्रीन खुलती है।
- Detail स्क्रीन में उपलब्ध description, adult/child price, duration, itinerary, inclusions और exclusions दिखते हैं।
- Detail से ग्राहक सीधे Booking या Custom Enquiry चुन सकता है।
- Custom Enquiry में नाम, 10 अंकों का मोबाइल, वैकल्पिक यात्रा तारीख, वयस्क/बच्चों की संख्या और संदेश लिया जाता है।
- Enquiry मौजूदा `complaints` workflow में `Tour Package Enquiry: <package>` विषय के साथ सेव होती है, जिससे Admin/Support की मौजूदा complaints queue में दिखाई देनी चाहिए।
- Input validation: package, नाम, मोबाइल, तारीख format, यात्री संख्या (वयस्क 1–50, बच्चे 0–50)।
- Existing booking RPC `create_tour_booking` अपरिवर्तित है।

## Validation
- `App.js` TypeScript transpile / JSX diagnostics: 0.
- `node --check` passed: `src/services/backend.js`, `src/services/maps.js`, `src/services/supabase.js`, `index.js`.
- ZIP integrity check passed.

## अभी बाकी / सीमाएँ
- Tour package photo upload: अभी schema/UI/storage flow नहीं जोड़ा गया; वर्तमान `tour_packages` में image column नहीं है।
- Enquiry customer contact data `complaints.description` में रखा जाता है; dedicated tour enquiry table/admin-specific enquiry status workflow अभी नहीं है।
- Live customer/admin end-to-end test नहीं किया गया।
- Android build/APK नहीं बनाई गई।

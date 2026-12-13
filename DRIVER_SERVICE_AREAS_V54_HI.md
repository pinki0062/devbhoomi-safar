# Driver Service Area Selection — v54

- Driver panel में **मेरे सेवा क्षेत्र** विकल्प जोड़ा गया।
- Driver केवल Admin द्वारा Active किए गए service areas चुन सकता है।
- चयन UUID आधारित है; locality के free-text नाम `uuid[]` में नहीं लिखे जाते।
- Driver अपना चयन बदलने पर Offline हो जाता है।
- Admin के Driver Approval कार्ड में Active क्षेत्रों की सूची और Driver के लिए क्षेत्र आवंटित करने का विकल्प है।
- Admin assignment के लिए `service_area_management` permission अनिवार्य है।
- Database RPCs duplicate IDs और inactive/missing areas को अस्वीकार करते हैं तथा audit log लिखते हैं।
- Migration: `20261130_driver_service_area_selection_assignment_v54.sql`.

## Setup
Migration Supabase project पर लागू की गई है। Expo app में `App.js` और `src/services/backend.js` अपडेट हैं।

## Remaining verification
एक वास्तविक Driver account और Admin account से चयन, assignment, permissions और Offline transition की end-to-end जाँच अभी बाकी है। Android test अंतिम चरण में होगा।

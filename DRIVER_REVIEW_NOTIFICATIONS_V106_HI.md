# Driver Review Notifications — v106

Admin द्वारा Driver profile, Driver document या Vehicle का review पूरा होने पर संबंधित Driver के `notifications` table में server-side notification बनती है। Approval, rejection और Driver suspension के लिए अलग संदेश हैं; rejection message में Admin द्वारा दिया गया कारण शामिल होता है। Document rejection पर corrected copy दोबारा upload करने का निर्देश भी दिया जाता है।

- Notifications उसी database transaction में insert होती हैं जिसमें review status और audit log update होते हैं।
- केवल `driver_verification` permission वाला authenticated Admin review कर सकता है।
- Existing approval checklist, rejection reason validation, audit logging और fixed `search_path` सुरक्षित रखे गए हैं।
- कोई private document URL/path notification में नहीं भेजा जाता।
- Expo app का मौजूदा Notifications section `getMyNotifications` के जरिए इन्हें पढ़ता है; नया panel बनाने की जरूरत नहीं है।
- Live end-to-end test अभी बाकी है क्योंकि Supabase में Driver profiles की संख्या 0 है। Fake driver/test notification नहीं बनाई गई।

Migration: `supabase/migrations/20261130181600_driver_review_notifications_v106.sql`

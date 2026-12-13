# Devbhoomi Safar v77 — In-app Notifications

## इस संयुक्त अपडेट में
- Customer, Driver और Hotel Owner panel में Notifications menu जोड़ा गया।
- Admin Owner panel में भी Notifications menu उपलब्ध है; Operator menu permission filtering लागू रहती है।
- Notifications सूची में नवीनतम 50 सूचनाएँ दिखती हैं।
- Notification को Read/पढ़ लिया mark करने का विकल्प जोड़ा गया।
- Backend query केवल logged-in user की notifications पढ़ती/अपडेट करती है; existing Supabase RLS का उपयोग होता है।
- Taxi booking status change पर Supabase का मौजूदा trigger Customer और Driver को notification rows बनाता है।

## जाँच
- App.js और src/services/backend.js TypeScript transpile/parser validation: 0 diagnostics.
- Supabase notifications table columns और user-scoped SELECT/UPDATE RLS policies verify किए।
- Existing taxi booking notification trigger और function verify किए।

## सीमाएँ / बाकी काम
- यह in-app notification inbox है, Android push notification नहीं।
- Push delivery के लिए Expo Notifications, Android credentials/FCM configuration और device token registration + delivery workflow अलग से पूरा करना होगा।
- SMS OTP live test के लिए Supabase Auth SMS provider (Twilio) credentials/configuration और वास्तविक मोबाइल OTP आवश्यक है।
- Google Maps proxy Edge Function deployed है; real route test के लिए valid Google Maps API key/secret और billing-enabled project चाहिए।
- Android APK/AAB build और वास्तविक device end-to-end test अभी बाकी हैं।

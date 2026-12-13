# Devbhoomi Safar v299 – Admin Partner Subscription UI

## इस संस्करण में
- Admin Owner के menu में Subscription Management जोड़ा।
- Driver, Hotel Owner और Vehicle Owner के लिए partner-wise plan list और plan create/update UI जोड़ा।
- Plan fields: Plan ID, नाम, अवधि (दिन), कीमत (₹), trial days.
- Admin User ID देकर one-time trial शुरू कर सकता है।
- Admin वास्तविक बैंक/UPI भुगतान की पुष्टि के बाद plan activate/renew कर सकता है।
- Backend RPC calls: `admin_upsert_partner_subscription_plan`, `admin_start_partner_subscription_trial`, `admin_activate_partner_subscription`.
- Admin को inactive plans देखने की अनुमति देने वाली RLS migration जोड़ी। Partner accounts को केवल active plans दिखेंगे।
- Android versionCode 299; package ID `com.devboomisafar.app`.

## सीमाएँ / जरूरी जाँच
- यह UI और RPC integration source-level पर जोड़ा गया है; Supabase migration अभी deploy नहीं हुई।
- अभी partner UUID manually देना पड़ता है; Admin partner search/list UI नहीं जोड़ा गया।
- Existing Driver subscription payment flow अभी legacy `driver_subscriptions` पर चलता है; उसे नए unified model में migrate करना बाकी है।
- Hotel booking और Vehicle/Taxis के वास्तविक server-side acceptance gates में unified subscription enforcement अभी नहीं जोड़ा गया।
- Razorpay/Cashfree webhook और वास्तविक online payment उपलब्ध नहीं हैं।
- Android device पर OTP, Maps, GPS, booking, hotel, parcel और subscription end-to-end tests नहीं हुए।
- इसलिए v299 APK-ready या final release नहीं है।

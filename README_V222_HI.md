# Devbhoomi Safar Taxi v222

यह v221 Taxi-only source का maintenance update है।

## इस अपडेट में
- Ride Start OTP सत्यापन के बाद booking status transition ठीक किया गया: `accepted` होने पर पहले `driver_arriving`, फिर `ongoing`।
- Supabase Edge Function `taxi-ride-otp` का यही सुधार live project पर v2 के रूप में deploy किया गया है।
- Android `versionCode` 222 किया गया।

## महत्वपूर्ण सीमाएँ
- यह source ZIP है, compiled APK नहीं।
- SMS delivery, Google Maps Places/Routes और वास्तविक ride flow अभी live driver/customer test से प्रमाणित नहीं हैं।
- Fare rules अभी database में 0 हैं; service areas में hill/plain driving windows configured नहीं हैं।
- Taxi service switches बंद रखे गए हैं; कोई नकली driver, vehicle, booking या fare नहीं जोड़ा गया।

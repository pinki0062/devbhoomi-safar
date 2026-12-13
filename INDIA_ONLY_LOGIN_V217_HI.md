# Devbhoomi Safar v217 — India Only Mobile OTP Login

## Login changes
- India-only launch के लिए country selector हटाकर fixed `🇮🇳 +91` prefix दिखाया गया है।
- User केवल 10 अंकों का भारतीय mobile number दर्ज करता है; input में अधिकतम 10 digits स्वीकार होते हैं।
- OTP request और OTP verification दोनों में backend को normalized `+91XXXXXXXXXX` format भेजा जाता है।
- OTP भेजने के बाद उसी नंबर का confirmation दिखता है और “मोबाइल नंबर बदलें” विकल्प उपलब्ध है।
- Existing Supabase `signInWithOtp` / `verifyOtp` flow बरकरार है; authentication backend को replace नहीं किया गया।
- Android versionCode को 217 किया गया है।

## Keyboard and project preservation
- v216 की मौजूदा KeyboardAvoidingView + ScrollView व्यवस्था और `softwareKeyboardLayoutMode: resize` बरकरार रखी गई है।
- Existing project files, Supabase services, booking modules and configuration को preserve किया गया है; नया app scaffold नहीं बनाया गया।

## Validation status
- Source ZIP integrity checked.
- `App.js` में login OTP request/verify paths की static review की गई।
- `app.json` JSON parse सफल।
- Expo dependency install, Android device test और APK build इस ZIP update में नहीं चलाए गए। APK केवल user के कहने पर बनाया जाएगा।

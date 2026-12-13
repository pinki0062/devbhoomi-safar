# Devbhoomi Safar — Taxi Sharing Search Patch (v221)

तारीख: 05 दिसम्बर 2026

## इस पैच में किया गया बदलाव
- Sharing Taxi ग्राहक खोज स्क्रीन पर Pickup और Drop के लिए वही Google Places autocomplete लगाया गया जो Local/Personal Taxi में उपयोग होता है।
- Pickup और Drop चुनने/भरने पर Google Maps/route proxy से सड़क Route, दूरी और अनुमानित अवधि निकालने का मौजूदा route flow Sharing Search पर भी सक्रिय किया।
- Sharing Search में यात्रा की तारीख और समय के आधार पर उपलब्ध trips को filter करने की सुविधा जोड़ी।
- सीटों की संख्या और मौजूदा pickup विकल्प (Self Pickup / Home Pickup) पहले की तरह रखे।
- मौजूदा Supabase RPC और booking acceptance flow को इस UI patch में नहीं बदला।

## तकनीकी जाँच
- TypeScript compiler parser check: `tsc --allowJs --checkJs false --jsx react --noEmit --skipLibCheck --target ES2020 --module commonjs App.js` सफल (कोई syntax diagnostic नहीं)।
- package.json और package-lock.json root dependency declarations match करते हैं।
- Android versionCode को 221 किया गया है ताकि नया APK पुराने 220 के ऊपर update हो सके। APK build इस पैच में नहीं हुआ। Dependencies install / EAS build और Android device tests अभी बाकी हैं।
- Google Maps Android SDK key को EAS `preview` environment में `GOOGLE_MAPS_ANDROID_API_KEY` नाम से secret के रूप में configure करना होगा।

## सीमाएँ
- Sharing trips की खोज अभी उपलब्ध trips को app में filter करती है; database query-level route/date filtering इस पैच में नहीं जोड़ी गई।
- वास्तविक Google Places, Google Routes, OTP, driver acceptance, fare cutoff, GPS tracking और Android APK को live backend तथा Android device पर end-to-end test करना बाकी है।

## Build profile
- EAS preview profile: internal distribution, Android APK, environment `preview`.
- Android package: `com.devbhoomisafar.app`; EAS project ID existing config में बरकरार है.

# Devbhoomi Safar v355 – Command-based AI Advertisement Draft Manager

## इस source update में
- Android `versionCode` 354 से 355 किया गया है। Package ID `com.devboomisafar.app` यथावत है।
- Admin Advertisement Studio में `कमांड से विज्ञापन Draft बनाओ` action जोड़ा गया है।
- Admin अपनी भाषा में विज्ञापन बनाने की कमांड लिखता है; मौजूदा `admin-generate-ad-copy` Edge Function से title/message बनते हैं।
- AI output मौजूदा `admin_save_ad` RPC के जरिए `platform` advertiser type के साथ Draft के रूप में सेव होता है।
- मौजूदा RPC इसे `approval_status='pending'` और `active=false` रखता है। सार्वजनिक प्रकाशन के लिए मौजूदा Admin approval workflow जरूरी है।
- Save के बाद Admin advertisement list पर जाता है।

## सीमाएँ – अभी पूर्ण AI ad operations नहीं
- कमांड से Pause/Delete/Reschedule या performance report अभी implement नहीं हैं।
- Command action इस समय स्वतः banner image generate/upload नहीं करता; मौजूदा AI image generator अलग action है।
- Date window command parsing अभी लागू नहीं है; Draft में start/end null रहते हैं।
- OpenAI Secret, Edge Function deployment, live Supabase call और Admin permission का live परीक्षण नहीं किया गया।

## Verification
- ZIP integrity और package-lock root dependency alignment जाँचे गए।
- `npm ci --ignore-scripts --no-audit --no-fund` execution environment की समय सीमा में पूरा नहीं हुआ।
- Babel/Expo dependencies उपलब्ध न होने के कारण JSX compile/export verify नहीं हुआ।
- APK build या Android device test नहीं किया गया।

## Safety
AI-generated content अपने-आप public नहीं होता। Existing database RPC उसे Pending/Inactive बनाता है। Admin approval आवश्यक है।

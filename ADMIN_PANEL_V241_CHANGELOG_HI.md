# Devbhoomi Safar v241 — Admin Panel बदलाव

आधार: Library में उपलब्ध `Devbhoomi-Safar-v237-Auth-Session-Fix-Source.zip` (अंदर project root `Devbhoomi-Safar-v232-ready`, Android versionCode 229)। यह v240 APK का source नहीं है; v241 एक अलग source-derived working revision है।

## किए गए बदलाव
- Admin navigation से Security Deposits menu हटाया।
- Driver Subscription Payment Review menu यथावत रखा।
- Financial Management और Payment Gateway menu यथावत रखे।
- Android versionCode को 241 किया।

## सीमाएँ / शेष काम
- पुराने security-deposit backend RPCs, database schema, partner registration gate और penalty settlement logic अभी source में मौजूद हैं; इस revision में उन्हें delete/disable नहीं किया गया है, क्योंकि ऐसा करने के लिए database migration और live backend impact review जरूरी है।
- Subscription screen में अभी driver payment request की manual verification है; daily ₹10, weekly ₹59, monthly ₹199 plans का live admin CRUD/plan editing इस revision में नहीं जोड़ा गया।
- यह source revision है, APK नहीं। EAS build और Android device testing इस environment में नहीं हुई।

# Devbhoomi Safar v71

v70 पर आधारित incremental Admin Panel fix.

## इस अपडेट में
- Admin Panel के `Reports & Revenue` menu पर जाने पर अब सीधे Taxi Finance Report screen खुलती है।
- पहले यह menu गलती से `bookingsList` खोल रहा था, इसलिए finance report screen तक पहुँचना संभव नहीं था।
- स्क्रीन में Refresh बटन से secured `admin_list_taxi_finance_report` RPC दोबारा चलती है।
- रिपोर्ट की server-side permission जाँच `reports` permission पर बनी रहती है; backend security को कमजोर नहीं किया गया।

## Expo
- यह बदलाव project source (`App.js`) में है।
- इस workspace में Expo Snack editor पर live publish/control action उपलब्ध नहीं है; इसलिए ZIP में source update किया गया है, live Snack publish का दावा नहीं है।

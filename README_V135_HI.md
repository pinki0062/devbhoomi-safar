# Devbhoomi Safar v135 – Hill Driving Time Management

v135 में मौजूदा Admin Service Area Management स्क्रीन को बढ़ाकर हर पहाड़ी locality के लिए अलग driving window सेट करने की सुविधा जोड़ी गई है।

- Morning Start और Night Close समय `HH:MM` (IST) में दर्ज करें।
- समय का validation App और Supabase RPC दोनों स्तर पर है।
- Admin Owner तथा `service_area_management` permission वाला Operator ही समय बदल सकता है।
- हर बदलाव Audit Log में सुरक्षित होता है।
- Taxi bookings और Sharing Taxi trips के मौजूदा database triggers इन समयों को enforce करते हैं।
- बिना configured समय वाले Hilly areas में booking/trip सुरक्षित रूप से blocked रहेगी।
- Plain areas पर hill driving time लागू नहीं होगा।

विस्तृत निर्देश: `HILL_DRIVING_TIME_ADMIN_V135_HI.md`.

APK इस ZIP में शामिल नहीं है; Expo/Snack project source अपडेट करने के बाद Android पर परीक्षण करें।

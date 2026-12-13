# Devbhoomi Safar v233 — Parcel Booking Form Upgrade

## इस बदलाव में
- Customer Panel के menu में Parcel Service entry जोड़ी गई। यह मौजूदा `parcel` platform service switch से नियंत्रित है; switch OFF होने पर ग्राहक को entry नहीं दिखेगी।
- Sender और Receiver के नाम, 10-digit मोबाइल और पूरे पते अनिवार्य किए गए।
- Parcel description, वास्तविक वजन (0 से अधिक और अधिकतम 500 KG), Length/Width/Height (CM, प्रत्येक 0 से अधिक और अधिकतम 500 CM) अनिवार्य किए गए।
- ये sender/receiver address और dimensions मौजूदा `parcel_bookings.parcel_details` JSON में सुरक्षित किए जाते हैं; नया database column आवश्यक नहीं।
- मौजूदा private parcel photo upload और Admin quote/status/delivery-proof workflow को बरकरार रखा गया।
- Parcel form में स्पष्ट चेतावनी जोड़ी गई कि वास्तविक taxi matching, driver handover/delivery OTP और sender/receiver live tracking अभी उपलब्ध नहीं हैं।

## अभी अधूरा / सेवा चालू न करें
- Parcel के लिए वास्तविक Outstation Taxi trip matching/assignment और departure/return availability।
- Driver द्वारा pickup/handover OTP और Receiver द्वारा delivery OTP का secure server-side verification।
- Sender/Receiver के अलग tracking access और Google Maps पर assigned taxi की वास्तविक live GPS location।
- Admin-configurable parcel rate card और server-side weight/volume/route fare quote।
- Driver-side parcel accept/reject, actual weight/dimension re-check, revised quote consent, in-transit status और driver delivery workflow।
- Masked/in-app calling, parcel-specific notifications, cancellation/refund/dispute workflow।

## Safety
Parcel service को Supabase में OFF ही रखें। मौजूदा Admin quote और Admin-confirmed delivery proof को driver OTP या live tracking न समझें। इस checkpoint में Google Maps, taxi booking और hotel code को जानबूझकर नहीं बदला गया।

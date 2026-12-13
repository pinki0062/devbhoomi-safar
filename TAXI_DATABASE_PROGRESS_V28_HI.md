# Devbhoomi Safar — Taxi Database Progress v28

## पूरा हुआ
- Supabase live project में `public.bookings.vehicle_category` column additive migration से जोड़ा गया।
- Column nullable रखा गया है, इसलिए पुराने bookings प्रभावित नहीं होते।
- `vehicle_id` assigned vehicle record के लिए अलग बना हुआ है।
- Live schema query से column मौजूद और nullable verify किया गया।
- Migration इसी active project के `supabase/migrations/` में रखा गया।

## अभी बाकी
- Customer taxi booking में vehicle category validation और service-area / Auto eligibility enforcement।
- Server-side fare quote और fare-rule snapshot।
- Driver approval, online status, vehicle assignment और accept/reject flow का end-to-end audit।
- Sharing taxi में minimum 2-hour advance booking और seat concurrency verification।
- Expo Android build तथा authenticated customer/driver/admin testing।

## सावधानी
यह migration database schema update है; इससे पूरा Taxi module अपने आप complete नहीं होता। Payment/OTP gateway integration फिलहाल deferred है।

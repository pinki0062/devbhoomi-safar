# Devbhoomi Safar v28

v28, v27 का additive update है। इसमें live Supabase migration `20261130_add_booking_vehicle_category.sql` शामिल है।

- `bookings.vehicle_category` अब live database में मौजूद है और nullable है।
- पुराने booking records सुरक्षित रहते हैं; `vehicle_id` का अर्थ नहीं बदला।
- Admin UI और Hotel module को हटाया या rebuild नहीं किया गया।
- Taxi module का बाकी server-side fare, service-area, driver workflow और shared-seat validation अभी development/testing में है।

Active Expo project root: `devbhoomi-v26-build/` (nested `v18work/` historical files हैं)।

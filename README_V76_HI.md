# Devbhoomi Safar v76 — संयुक्त Admin + Expo विज्ञापन integration

## इस संयुक्त अपडेट में
- v75 तक के मौजूदा Customer, Driver, Hotel, Taxi और Admin modules सुरक्षित रखे गए हैं।
- Admin विज्ञापन form में Gallery से 10:3 बैनर फोटो चुनने और private `advertisement-images` bucket में upload करने की सुविधा जोड़ी।
- Admin विज्ञापन सूची में सुरक्षित signed image preview जोड़ा।
- Home screen पर केवल approved, active और date-valid advertisements दिखाने का feed जोड़ा; message काली strip पर दिखता है।
- Expo backend service में `get_active_advertisements`, signed image URLs और Admin upload helper जोड़े।
- Upload पर 5 MB और JPG/PNG/WEBP validation लागू। Storage RLS में Admin permission और user-folder scope live database पर पहले से लागू हैं।
- Live Supabase migration history में `20261130110239 public_active_ads_and_private_image_storage_v76` मौजूद है; इस ZIP में उसका migration identifier और verified storage/RPC setup documentation शामिल है।

## जाँच
- `node --check App.js`
- `node --check src/services/backend.js`
- ZIP integrity test

## सीमाएँ
- इस ZIP से Expo Snack स्वतः publish नहीं होता; यह updated project source backup है।
- Live ad rendering वास्तविक approved ad record और image upload के बाद ही दिखाई देगी। अभी live `ads` table में 0 records हैं।
- SMS OTP, payment gateway और Maps provider की production credentials अलग से configure/test करनी होंगी।

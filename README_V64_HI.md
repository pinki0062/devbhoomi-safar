# Devbhoomi Safar v64 — Admin Taxi Live Monitoring

## इस संस्करण में
- Admin Booking Management के अंतर्गत Active Taxi Booking पर `Driver Live Location देखें` विकल्प जोड़ा गया।
- चुनी गई Booking की Live Location हर 15 सेकंड में refresh होती है; स्क्रीन बदलने या Monitoring बंद करने पर polling रुक जाती है।
- Driver का नाम, booking status, latitude/longitude, GPS accuracy, last update time और 2 मिनट से पुरानी Location का stale संकेत दिखता है।
- `Google Maps में खोलें` विकल्प से Admin location को बाहरी Google Maps में देख सकता है।
- Backend में नया RPC `admin_get_taxi_driver_live_location_monitor(p_booking_id)` जोड़ा गया। यह केवल signed-in Admin/Operator को `booking_management` permission होने पर active ride की Location देता है।

## सुरक्षा और सीमाएँ
- Admin RPC booking-management permission जाँचता है; anon/public execute बंद है।
- Driver की Location तभी उपलब्ध होगी जब Driver ने उसी Active Ride के लिए Location Sharing शुरू की हो और GPS update पहुँची हो।
- App में यह 15 सेकंड polling आधारित monitoring है؛ continuous map animation, route replay या ETA शामिल नहीं है।
- Android Background GPS के वास्तविक व्यवहार की physical-device testing अभी बाकी है।

## जाँच
- `node --check App.js` सफल।
- `node --check src/services/backend.js` सफल।
- Supabase migration `admin_taxi_live_location_monitor_v64` लागू की गई।

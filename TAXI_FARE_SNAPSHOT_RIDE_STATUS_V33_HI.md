# Devbhoomi Safar v33 — Taxi Fare Snapshot और Driver Ride Status

## Expo बदलाव
- Taxi booking अब direct table insert की जगह `create_taxi_booking_with_quote` RPC इस्तेमाल करती है।
- Booking के लिए vehicle category और route distance जरूरी हैं।
- Route source `google_directions` या `manual_provisional` के रूप में दर्ज होता है।
- Driver Ride screen में Open Rides और Active Rides अलग दिखाई जाती हैं।
- Driver क्रम से Accepted → Driver Arriving → Ongoing → Completed कर सकता है।
- Service Area सूची में पुराने क्षेत्रों को edit करके Hilly/Plain classify करने का विकल्प जोड़ा गया।

## Supabase बदलाव
- `bookings.fare_snapshot` JSONB में server-calculated fare breakdown सेव होता है।
- Booking create RPC active service area, terrain और Auto permission जाँचता है।
- Fare quote और booking insert एक server-side transaction में होते हैं।
- Driver status RPC केवल assigned driver को valid next status में जाने देता है।
- Active assigned rides के लिए authenticated RPC जोड़ा गया।

## महत्वपूर्ण सीमाएँ
- Live Supabase में 91 active service areas पहले unclassified पाए गए थे। Admin को हर locality का Hilly/Plain प्रकार सेट करना होगा; तब तक संबंधित taxi booking को fare snapshot के साथ create नहीं किया जा सकेगा।
- Google Maps API key और Android runtime route test अभी बाकी हैं। Manual distance को provisional source के रूप में mark किया जाता है।
- Real authenticated Customer/Driver end-to-end test अभी नहीं हुआ।

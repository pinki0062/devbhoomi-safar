# Taxi Module Security Audit — v138

तारीख: 30-11-2026

## जाँची गई मुख्य सुविधाएँ
- Local Taxi और Outstation Personal Taxi booking
- Google Routes से route distance और server fare quote
- Sharing Taxi trip publication और customer seat booking
- Driver online/approval और vehicle approval gates
- Hill-area driving time enforcement
- Driver live-location sharing और ride status lifecycle

## इस audit में मिले और ठीक किए गए मुद्दे

### 1. Sharing Taxi trip table पर broad public read
पहले `shared_taxi_trips` पर `anon` और सभी authenticated users के लिए scheduled trip rows की direct SELECT policy थी। इसे हटाया। Customer app पहले से `customer_list_available_sharing_trips()` RPC इस्तेमाल करती है; अब RPC केवल आवश्यक listing fields लौटाती है और authenticated user की जाँच करती है। Driver-owned, customer-booked और authorized-admin read policies बरकरार हैं।

### 2. Taxi booking RPC को सीधे call करके route distance spoof करने का जोखिम
पहले authenticated client पुराना `create_taxi_booking_with_quote` writer RPC सीधे call कर सकता था और मनचाही दूरी भेज सकता था। उस direct RPC की execute permission revoke की। नया `create_taxi_booking_with_quote_server` केवल `service_role` execute कर सकता है और JWT role को server-side verify करता है।

`google-maps-proxy` Edge Function अब user JWT को `auth.getUser()` से validate करती है, Google Routes server से दूरी लेती है और server-only RPC को service-role client से call करती है। Edge Function version 4 deploy हुई; JWT verification enabled है।

## अन्य सुरक्षा जाँच
- Driver accept, driver online, ride status, sharing booking/cancellation, location RPCs: anon execute disabled; authenticated execute enabled.
- Hill-area time triggers: Taxi bookings और Sharing Taxi trips दोनों पर मौजूद।
- Sharing Taxi customer booking: RPC में 2-hour advance, available seats, approved/online driver, approved/active vehicle और authorized pickup-area checks मौजूद।
- Driver live location: अलग RPCs से update/read/stop होती है; ride end पर location cleanup trigger मौजूद।

## Verification
- Supabase migration v137 और v138 apply सफल।
- Sharing Taxi broad public policy हटने की पुष्टि।
- Customer feed RPC: anon execute false, authenticated true; सीमित return fields की पुष्टि।
- पुराना direct taxi booking writer: anon/authenticated execute false।
- नया server writer: anon/authenticated execute false, service_role execute true।
- Simulated JWT guard test पास: authenticated role reject; service_role role server guard पार कर payload validation तक पहुँचा। कोई वास्तविक booking insert नहीं हुई।
- `google-maps-proxy` version 4 ACTIVE और `verify_jwt=true` की पुष्टि।
- App.js और backend.js Node syntax checks पास।

## अभी बाकी वास्तविक परीक्षण
- Google Maps API key और Edge Function runtime secret उपलब्धता की पुष्टि वास्तविक request से करनी है; secret value को पढ़ा/दिखाया नहीं गया।
- वास्तविक customer/driver accounts से Local Taxi booking, driver accept, status changes, cancellation और location sharing end-to-end test बाकी है।
- Sharing Taxi में वास्तविक seat booking, concurrent seat contention और cancellation/refund flow test बाकी है।
- Android Expo run/build अभी नहीं किया गया।

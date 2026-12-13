# Devbhoomi Safar v138 — Taxi Security Hardening

## इस अपडेट में
- Sharing Taxi की `shared_taxi_trips` table पर broad public scheduled-trip SELECT policy हटाई गई।
- Customer feed अब authenticated RPC से सीमित fields ही लौटाती है: Trip ID, Pickup, Drop, Departure, Total/Available Seats, Fare per Seat, Pickup District और Locality। Driver ID, Vehicle ID, internal penalty fields और coordinates feed response में नहीं दिए जाते।
- Customer feed की eligibility checks बरकरार: कम-से-कम 2 घंटे आगे departure, available seats, active Service Area, approved/online Driver, तथा approved/active Vehicle और authorized Service Area matching।
- Taxi booking creation अब `google-maps-proxy` Edge Function से server-verified Google Routes distance लेकर ही service-role-only RPC के माध्यम से होती है।
- पुराने authenticated direct booking-writer RPC की execute permission revoke की गई, ताकि client सीधे नकली route distance देकर booking/fare न बना सके।
- Edge Function अब caller का JWT `auth.getUser()` से verify करती है, फिर server-side service-role client से booking RPC call करती है।
- Hill Driving Time, terrain classification, Auto eligibility, two-wheeler distance limits और server fare calculation बरकरार।

## Supabase बदलाव
- Migration v137: `sharing_customer_feed_minimize_public_data_v137`
- Migration v138: `taxi_booking_edge_only_server_quote_v138`
- Edge Function `google-maps-proxy` deployed version 4; JWT verification enabled.

## सत्यापन
- Database ACL: पुराना direct taxi writer anon/authenticated से बंद; नया server writer केवल service_role के लिए खुला।
- Simulated JWT guard test: authenticated role को server-only RPC से रोका गया; service_role guard पार कर invalid payload validation तक पहुँचा। कोई booking insert नहीं किया गया।
- Sharing Taxi RLS: broad public policy हटाई; customer, driver और authorized admin policies बरकरार।
- Customer RPC execute: authenticated true, anon false; response schema में केवल आवश्यक feed fields।
- `App.js` और `src/services/backend.js` syntax checks तथा ZIP integrity test पास।

## अभी बाकी
- वास्तविक Customer/Driver test accounts से end-to-end Taxi/Sharing booking, accept, cancel और location-sharing परीक्षण।
- Google Maps API key / Edge Function runtime secrets की मौजूदगी और live route request की पुष्टि Dashboard पर वास्तविक test के दौरान करनी होगी।
- Android/Expo build अभी publish नहीं हुआ; Snack में नया ZIP स्वतः import नहीं हुआ।

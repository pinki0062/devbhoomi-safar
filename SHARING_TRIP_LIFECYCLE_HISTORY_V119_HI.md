# Devbhoomi Safar v119 — Sharing Taxi Trip Lifecycle & History

## लागू बदलाव
- `get_my_sharing_bookings()` अब Customer की केवल अपनी Sharing Taxi bookings देता है और Pickup District/Locality भी लौटाता है।
- `driver_list_my_sharing_trips()` अब Driver की केवल अपनी Trips देता है तथा Confirmed और Cancelled bookings/seats के अलग-अलग totals लौटाता है।
- Customer History में Pickup Area, Booking Status और Trip Status के Hindi/English labels दिखते हैं।
- Driver Panel में confirmed passengers, cancelled bookings और released seats के totals दिखते हैं।
- Start, Complete और Cancel के मौजूदा state transitions सुरक्षित रखे गए हैं। Existing notification triggers Trip Started/Completed/Cancelled और booking cancellation के लिए बने रहते हैं।
- दोनों RPCs का execute केवल authenticated role को है; anon execute बंद है।

## सत्यापन
- Supabase migration सफल।
- RPC return schemas और permissions query से verify किए गए।
- वास्तविक Sharing Taxi records अभी शून्य हैं; इसलिए वास्तविक Passenger/Driver lifecycle test नहीं चलाया गया।
- Expo Snack अपने-आप update नहीं होता; ZIP source में बदलाव हैं।

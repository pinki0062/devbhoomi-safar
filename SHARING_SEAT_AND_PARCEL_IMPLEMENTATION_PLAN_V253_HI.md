# Devbhoomi Safar — Sharing Seat + Parcel Capacity Implementation Plan (v253)

**आधार:** `Devbhoomi-Safar-v252-AI-Advertisement-Studio-Menu-Fix.zip`  
**स्थिति:** Source audit और implementation specification; production DB पर कोई बदलाव नहीं।

## 1. v252 में सत्यापित मौजूदा व्यवहार

- `src/services/backend.js` में `createSharedTaxiTrip()` कुल सीट और कुल रूट किराया भेजता है।
- `bookSharingSeats()` केवल `p_seats` संख्या भेजता है; चुने हुए seat numbers भेजने का API नहीं है।
- `getAvailableSharedTrips()` पहले `currentUser()` मांगता है; इसलिए मौजूदा feed anonymous/public नहीं है।
- `App.js` के Sharing Search UI में `seats` numeric field है और 1–12 hard-coded validation है।
- ग्राहक को booking request भेजने का संदेश मिलता है; driver accept करने पर ही booking confirmed होती है।
- लाइव Supabase में `shared_taxi_bookings.status='pending'` अस्थायी रूप से सीट reserve करता है; driver reject पर reservation release होती है।
- लाइव `shared_taxi_trips` में `total_seats`, `available_seats`, `total_route_fare`, `fare_cutoff_at` मौजूद हैं।
- `vehicles` में `seats` है, लेकिन वास्तविक seat map / seat position / cargo zones का अलग schema नहीं है।
- `parcel_bookings` में trip reference या cargo-space allocation fields नहीं हैं।

## 2. आवश्यक नया डेटा मॉडल (migration design)

### Vehicle seat configuration
- प्रति वाहन एक Admin-approved seat layout version.
- प्रत्येक passenger seat: stable `seat_code`, row/position, `front|middle|rear`, active flag.
- Driver seat को passenger inventory में शामिल नहीं करना.
- Vehicle capacity = approved passenger-seat records; trip passenger capacity इससे अधिक नहीं हो सकती.

### Trip inventory
- Trip publish होते समय approved vehicle layout का immutable snapshot.
- Driver द्वारा passenger के लिए खोली गई सीटें और parcel के लिए बंद/आरक्षित zones.
- Trip seat state: `available`, `pending`, `confirmed`, `parcel_reserved`, `closed`.
- Unique constraint `(trip_id, seat_code)` और transactional RPC; एक सीट दो ग्राहकों को नहीं मिल सकती.
- पुराने trips/booking records को backfill करके fabricated seat numbers नहीं देने; legacy trips पुराने count-based flow में रहें या स्पष्ट migration mapping के बाद ही नए flow में जाएँ.

### Parcel cargo allocation
- Parcel booking में optional `sharing_trip_id`, driver review status, weight, dimensions/volume और allocated cargo-zone.
- Cargo zone की क्षमता और occupancy अलग से track हो.
- Passenger seat zone और cargo zone overlap न कर सकें.
- Parcel acceptance/rejection भी driver review + atomic capacity update से हो.

## 3. RPC / transaction contract

1. `customer_list_public_sharing_trips()` — anon/authenticated read-only sanitized fields; customer/driver phone, private IDs या internal metadata expose न हों. केवल scheduled, future, enabled service trips.
2. `book_sharing_seat_numbers()` — authenticated; trip row lock; departure/cutoff server-side `now()` check; selected seat codes validate; all seats atomically pending; home pickup fields/₹100 advance preserve.
3. `driver_review_sharing_booking()` — existing lifecycle retain; accept => pending seats confirmed; reject/cancel => seat inventory released.
4. `driver_set_trip_capacity()` — driver-owned trip only; cannot close/convert seats already pending/confirmed; parcel zone changes must not displace existing passenger commitments.
5. `book_trip_parcel()` / `driver_review_trip_parcel()` — trip/route/date validation, weight/volume/zone capacity and atomic allocation.
6. Departure cutoff must reject all new passenger/parcel reservations exactly at or after `departure_at`; cron is only cleanup/fare finalization, not the security boundary.
7. Public list must not allow direct table access; revoke broad anon table privileges and expose only safe RPC columns.

## 4. Fare calculation contract

- Existing rule retained: route base fare divided by confirmed passenger seats at departure cutoff.
- Front seat surcharge +₹10; middle +₹5; rear +₹0, added to driver earnings separately from base fare.
- Home pickup: ₹100 advance is adjusted against total, not an extra charge; round-trip home distance charge ₹12/km/person remains separate.
- Parcel earning is additional driver earning and is not capped by the route base fare.
- Do not implement the previously discussed ₹800/₹600 minimum earning: the amount is unresolved and needs an explicit business decision.
- Fare allocation and rounding must be deterministic to paise, with final booking totals summing exactly to the trip fare allocation plus seat surcharges/home pickup charges.

## 5. Required UI changes

- Sharing trip public listing loads without login; booking action asks for OTP login.
- Replace numeric seat count field with vehicle-specific seat map and selectable numbered seats.
- Clearly show available / pending / booked / parcel-reserved / closed states.
- Driver publish screen: passenger-only / parcel-only / both, seats offered, parcel zones and capacity, mark full.
- Driver pending requests screen shows selected seat codes and parcel dimensions/weight; accept/reject actions.
- Preserve Local Taxi, Personal Outstation, Hotel, standalone Parcel, Admin, maps, OTP and other existing modules.

## 6. Acceptance tests before release

- Two simultaneous customers request same seat: exactly one reservation succeeds.
- Driver reject/cancel releases only that booking's seats.
- Driver cannot close a seat/zone already pending or confirmed.
- Passenger and parcel allocations never overlap physically or exceed approved vehicle capacity.
- Passenger count cannot exceed approved seat layout, regardless of arbitrary client input.
- Booking and parcel acceptance fail at/after departure using database time.
- Anonymous user can view only sanitized public trip data; cannot book or read private booking data.
- Existing driver approval, service-area authorization, 2-hour publish guard, fare cutoff, Home Pickup advance, audit logs and notifications continue working.
- Test legacy trips and historical bookings; do not rewrite old fare/seat history.
- Run full Android build and device tests for OTP, Maps/route line, GPS, public feed, seat booking, driver approval, parcel booking and all four home facility icons.

## 7. Release safety

- This document is not a production migration and must not be applied as SQL.
- No production DDL/DML has been executed for this work.
- Do not mark v253 complete or build a release APK until schema migration, RPCs, app UI, RLS, concurrency tests and Android end-to-end tests all pass.

## 8. v253 incremental implementation (7 Dec 2026)
- Added draft RPC `book_sharing_seat_numbers(p_trip_id, p_seat_codes, ...)` which validates unique selected seat codes, serializes trip requests, checks seat inventory availability, then delegates existing driver/service-area/vehicle/home-pickup validation to the existing `book_sharing_seats` RPC.
- Added a draft booking-status trigger to move pending seat inventory to confirmed on acceptance and release pending seats on rejection/cancellation.
- Added client service wrapper `bookSharingSeatNumbers()` in `src/services/backend.js` with duplicate/empty selection validation.
- These changes are draft source code only. They have not been applied to Supabase and are not yet wired into the customer UI. The exact status values and RPC grants/RLS still require validation against the live schema before deployment.

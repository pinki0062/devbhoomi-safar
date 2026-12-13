# v253 — Sharing RPC Implementation Checklist

यह checklist migration draft के साथ लागू होने वाले database RPC और app integration की अगली कार्यसूची है। यह SQL execution approval नहीं है।

## A. Booking RPC
- [ ] `book_sharing_seat_numbers(p_trip_id uuid, p_seat_codes text[], p_pickup_option text, p_home_pickup_address text)`
- [ ] `auth.uid()` अनिवार्य; trip row `FOR UPDATE` lock.
- [ ] `departure_at > now()` और trip status scheduled जाँच.
- [ ] हर चुनी सीट उसी trip की approved snapshot inventory में हो.
- [ ] केवल `available` सीट pending की जाए; सभी सीटें एक transaction में reserve हों, एक भी unavailable हो तो पूरी request rollback.
- [ ] प्रति सीट front ₹10 / middle ₹5 / rear ₹0 surcharge; पुराने route-fare cutoff और ₹100 Home Pickup advance नियम सुरक्षित.
- [ ] पुराने count-based RPC को legacy trips के लिए सुरक्षित रखें; historical bookings पर नकली seat codes न बनें.

## B. Driver decision / cancellation
- [ ] Existing `driver_review_sharing_booking` को सुरक्षित रूप से extend करें: Accept पर उसी booking की pending seats confirmed.
- [ ] Reject पर उसी booking की pending seats available; दूसरे booking की सीट न छुए.
- [ ] Customer cancellation पर केवल उस booking की pending/confirmed seats policy के अनुसार release.
- [ ] Trip ownership और driver approval/vehicle approval की मौजूदा checks न हटें.

## C. Public trip feed
- [ ] `customer_list_public_sharing_trips()` anon/authenticated के लिए केवल safe public fields लौटाए.
- [ ] Driver phone, customer data, private metadata, raw IDs/financial internals expose न हों.
- [ ] Booking RPC फिर भी authenticated रहे.
- [ ] Public listing को सीधे base tables पर broad anon SELECT देकर implement न करें.

## D. Driver capacity and parcel
- [ ] Driver अपने trip पर केवल available seats close/open कर सके; pending/confirmed seats नहीं.
- [ ] Cargo zone capacity weight + volume + dimensions से validate हो.
- [ ] Passenger seats और cargo zone physical overlap नहीं कर सकते.
- [ ] Parcel request pending → driver accepted/rejected; accept पर cargo capacity atomically allocate.
- [ ] Passenger commitments को अधिक कमाई वाले parcel के लिए हटाया नहीं जा सकता.

## E. App integration and release gates
- [ ] Backend wrappers और typed response mapping.
- [ ] Customer public feed (logout state में भी browse), OTP gate at booking.
- [ ] Vehicle-specific seat map; status legend; seat surcharge preview.
- [ ] Driver seat/cargo controls and request review screen.
- [ ] Concurrency tests, RLS tests, legacy-trip tests, departure cutoff tests.
- [ ] Android OTP, Google Maps route, GPS, Hotel, Parcel and four home facility icons regression.

**Release blocker:** Existing live RPC definitions and exact booking schema must be reconciled before replacing any production function. No production database change is authorized by this draft.

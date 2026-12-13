# Devbhoomi Safar — Sharing Taxi History, Cancellation & Driver Trips v35

## इस अपडेट में
- Customer Booking History में Sharing Taxi bookings अलग रिकॉर्ड के रूप में दिखती हैं: pickup/drop, departure, seats, amount, booking status और trip status।
- Customer अपनी confirmed Sharing Taxi booking को केवल scheduled और departure से पहले cancel कर सकता है।
- Cancellation transaction में booking row और trip row lock होते हैं; booking एक बार ही cancel होती है और सीटें total_seats से अधिक हुए बिना वापस जुड़ती हैं।
- Driver अपने सभी Sharing Trips (पुरानी/आने वाली) देख सकता है, चाहे वह अभी Online हो या Offline।
- Driver scheduled trip को Start या departure से पहले Cancel कर सकता है; started trip को Complete कर सकता है।
- Driver द्वारा trip cancel करने पर सभी confirmed passenger bookings cancelled होती हैं और trip के लिए seats reset होती हैं।
- सभी नए RPC केवल authenticated role को execute करने की अनुमति देते हैं; anon/PUBLIC बंद हैं।

## नए Supabase RPC
- `get_my_sharing_bookings()`
- `get_my_sharing_trips()` (नाम: `driver_list_my_sharing_trips()`)
- `driver_update_sharing_trip_status(p_trip_id, p_new_status)`
- `cancel_sharing_booking(p_booking_id)` को सुरक्षित row-lock / seat-release logic के साथ replace किया गया।

## महत्वपूर्ण नियम
- ग्राहक cancellation केवल confirmed booking और scheduled trip में संभव है।
- Trip शुरू/depart हो जाने पर customer cancellation बंद है।
- Driver trip lifecycle: scheduled → started → completed; scheduled → cancelled.
- Driver cancellation के बाद passenger की confirmed booking भी cancelled होती है।
- Refund/payment gateway का वास्तविक भुगतान/refund अभी शामिल नहीं है; Payment Gateway चरण में जोड़ा जाएगा।

## जाँच की स्थिति
- Supabase migration apply हुई और चारों RPC मौजूद हैं।
- ACL जाँच: anon execute=false, authenticated execute=true.
- `node --check App.js` और `node --check src/services/backend.js` सफल।
- Android पर दो अलग customer accounts, live seat concurrency, actual driver/customer login और UI end-to-end test अभी बाकी हैं।

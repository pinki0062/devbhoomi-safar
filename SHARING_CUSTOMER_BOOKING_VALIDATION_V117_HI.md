# Devbhoomi Safar v117 — Sharing Taxi Customer Booking सुरक्षा

## इस चरण में
- Customer Sharing Taxi feed अब `customer_list_available_sharing_trips()` RPC से आती है।
- Customer को केवल वही scheduled Trips मिलेंगी जिनमें सीटें उपलब्ध हों, departure कम-से-कम 2 घंटे दूर हो, Driver approved और online हो, Vehicle approved और active हो, तथा Trip का pickup Service Area active और Driver के saved/Admin-authorized Service Areas में हो।
- Booking RPC `book_sharing_seats` अब Trip row lock करके Driver, Vehicle, Service Area, departure time और seats की स्थिति दोबारा जाँचता है।
- Seats की कटौती और Booking insert एक ही database transaction में होते हैं; parallel requests में उपलब्ध सीटों से अधिक booking नहीं हो सकती।
- Booking audit log में pickup area/district/locality और booking के बाद बची सीटें दर्ज होती हैं।
- पुरानी ऐसी Trips जिनका pickup_service_area_id नहीं है, Customer listing/booking में नहीं आएँगी; पुराना data delete नहीं किया गया।
- 2 घंटे की advance booking policy और 1–12 seats validation बरकरार।

## Supabase
Migration: `sharing_customer_trip_validation_and_atomic_booking_v117`

## Uttarakhand coverage
सभी 13 जिले और वर्तमान 91 Active Localities बरकरार। Terrain classification स्वतः नहीं किया गया।

## Validation सीमा
Migration apply सफल। Source-level TypeScript transpile और ZIP integrity जाँची गई। वास्तविक customer/driver accounts से end-to-end booking test अभी बाकी है।

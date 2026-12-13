# Devbhoomi Safar — Taxi Ride Matching v57

## इस संस्करण में
- Driver के Open Taxi Requests अब `fare_snapshot.pickup_locality` के आधार पर उसके Driver/Admin-assigned active Service Areas से मिलाए जाते हैं।
- पुराने bookings जिनमें pickup locality snapshot नहीं है, उनमें pickup text fallback रखा गया है।
- Accept करते समय भी वही locality validation दोबारा server-side होती है।
- Vehicle category, active + approved vehicle, approved + online driver, pending booking और atomic assignment की जाँच बरकरार है।
- सफल accept पर booking event और audit log दर्ज होते हैं।

## सीमाएँ
- Locality मिलान नाम के आधार पर है; GPS radius/polygon geofencing अभी नहीं है।
- Google Maps API key/Billing setup और वास्तविक device test अलग से बाकी हैं।
- Database function checks सत्यापित किए गए; वास्तविक Customer/Driver accounts से end-to-end ride test अभी नहीं हुआ।

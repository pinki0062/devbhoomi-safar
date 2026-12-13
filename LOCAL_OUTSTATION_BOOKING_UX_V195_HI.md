# Devbhoomi Safar — Local / Outstation Taxi UX v195

## बदलाव
- Local Taxi में ग्राहक के सामने नाम, मोबाइल, Pickup, Drop और Vehicle ही रखे गए हैं।
- Local Taxi की यात्रा तारीख/समय ऐप submit के समय वर्तमान समय से सेट करता है।
- Pickup GPS बटन और Google Places suggestions तथा Google Routes distance flow मौजूदा integration से उपयोग होते हैं।
- Outstation Taxi का पूरा फॉर्म (नाम, मोबाइल, Pickup, Drop, तारीख, समय, वाहन और अनुमानित दूरी) यथावत है।

## अभी शेष / सीमाएँ
- Local Taxi का live nearest-driver auto-dispatch, driver accept/reject push flow और customer live matching इस UI patch में नया implement नहीं किया गया है। Backend में open bookings और accept taxi booking functions मौजूद हैं, पर end-to-end dispatch और device testing अलग से आवश्यक है।
- Google Maps API configuration, GPS permission, route calculation, fare rules, approved online drivers और Supabase RLS की वास्तविक Android testing आवश्यक है।
- Taxi matching को Uttarakhand aggregator legal clearance/licensing से पहले public launch न करें।

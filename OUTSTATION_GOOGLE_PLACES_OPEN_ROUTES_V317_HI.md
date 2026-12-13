# Devbhoomi Safar v317 — Google Places Open Routes

## निर्णय
- Outstation Personal/Sharing में पुरानी 91 Active Service Areas की locality whitelist अनिवार्यता हटाई।
- Driver अपनी Outstation Sharing Trip Google Places Pickup/Drop, तारीख/समय, वाहन, सीट और route distance के साथ प्रकाशित कर सकता है।
- Customer किसी भी valid Google Places route पर उपलब्ध Sharing Trip खोजकर सीट बुक कर सकता है।
- Outstation Personal में अधिकतम 2 intermediate stops रहेंगे; हर stop के लिए Google Place ID और valid GPS coordinates जरूरी हैं, लेकिन 91-area whitelist नहीं।
- Driver approval और Online status के लिए Service Area selection अब अनिवार्य नहीं।
- Local Taxi fare/terrain, Hill timing, two-wheeler local limits और Local Taxi dispatch के लिए मौजूदा Admin Service Area configuration सुरक्षित रखी गई है।
- Tourism destinations/ads/offers अलग Tourism module में ही रहेंगे।

## सुरक्षा/सीमाएँ
- Driver approval, approved active vehicle, authentication, RTO fare rules, 2-hour Sharing publish validation, seat capacity और fare cutoff नियम नहीं हटाए गए।
- Customer Sharing feed में service_area join/filter हटाया; scheduled trip, seats, approved driver/vehicle और online status filters बचे।
- v313 का trigger हटाया जो Sharing pickup/drop को 91 Service Areas में बाँधता था।
- v314 Outstation Personal Stop validation अब locality whitelist के बजाय Google Place ID + coordinate validation करती है।
- यह migration अभी source में है; Live Supabase deployment और वास्तविक Android/Booking tests नहीं हुए।

- v312 का destination-locality whitelist trigger भी हटाया गया; Google Places destination अब 91 locality list में होना जरूरी नहीं।
- शेष निर्भरता: Local Taxi और Outstation Personal fare calculation में pickup terrain अभी Admin Service Area locality lookup से जुड़ा है। इसे हटाने के लिए विश्वसनीय district/terrain fallback चाहिए; बिना सही terrain mapping के fare गलत हो सकता है। इस कारण 91 records को अभी delete नहीं किया गया।

# Devbhoomi Safar — Taxi Live Readiness Correction v149

तारीख: 01 December 2026

यह रिपोर्ट live Supabase के read-only audit पर आधारित है और `TAXI_END_TO_END_AUDIT_V100_HI.md` के पुराने readiness counts को supersede करती है।

## वर्तमान live स्थिति
- Active Service Areas: 91
- Terrain configured: 91/91
  - Hilly: 71
  - Plain: 20
  - Unconfigured: 0
- Active Fare Rules: 0 (कुल Fare Rules: 0)
- Approved Driver Profiles: 0
- Active Vehicles: 0
- Approved Hotels: 0
- Hilly areas with driving windows configured: 0/71

## महत्वपूर्ण निष्कर्ष
1. पुराने v100 audit में `0 terrain configured` लिखा है; यह अब live स्थिति से मेल नहीं खाता। सभी 91 active areas पर terrain निर्धारित है।
2. 71 Hilly areas में `morning_start_time` और `night_close_time` दोनों सेट नहीं हैं। Night-driving restriction को production-ready मानने से पहले Admin को सही स्थानीय समय तय करना होगा। किसी इलाके का समय अनुमान से नहीं भरा गया।
3. कोई active fare rule मौजूद नहीं है। 10 terrain × vehicle-category combinations की दरें Admin द्वारा वास्तविक business policy के अनुसार तय होनी बाकी हैं।
4. Approved driver profile और active vehicle शून्य हैं; taxi dispatch readiness पूर्ण नहीं है।
5. Approved hotel शून्य है; hotel marketplace में live customer inventory उपलब्ध नहीं है।

## सुरक्षा और सीमा
- यह केवल SELECT आधारित audit था।
- कोई fare, driving window, hotel approval, driver, vehicle या booking record नहीं बनाया/बदला गया।
- Driver/vehicle approval वास्तविक documents और Admin review के बिना नहीं करना है।
- Route distance booking flow में `google-maps-proxy` Edge Function के server-side `create_taxi_booking` action से लिया जाता है; Edge Function secrets/runtime की स्वतंत्र production verification अभी बाकी है।

## अगला काम
- Admin-configurable hill windows के लिए प्रत्येक service area का सही समय business owner से तय करना।
- Admin Fare Management में वास्तविक approved rates भरना।
- Driver/vehicle onboarding और approval workflow को वास्तविक documents मिलने पर पूरा करना।
- Hotel owner verification और approved room inventory उपलब्ध कराना।

# Devbhoomi Safar — Taxi Fare Estimate Progress v31

## इस संस्करण में
- Supabase `service_areas.area_type` जोड़ा: `hilly` / `plain` (पुराने records NULL रहते हैं; कोई terrain अनुमान से नहीं भरा गया)।
- Admin Service Area screen में terrain selector जोड़ा और save/status update में मौजूदा terrain सुरक्षित रखा।
- Customer Local/Personal/Outstation taxi forms में optional approximate distance input जोड़ा।
- Fare estimate के लिए active pickup locality का सबसे विशिष्ट matching area type resolve करके existing `quote_taxi_fare` RPC call किया जाता है।
- Fare estimate उपलब्ध न हो तो booking request फिर भी भेजी जाती है और कारण दिखाया जाता है।
- Customer-provided distance को केवल provisional estimate कहा गया है; final fare नहीं।
- Personal/Outstation booking type को database के accepted `outstation_personal` value से map किया गया।

## महत्वपूर्ण सीमाएँ
- Route distance अभी user-entered estimate है, Maps/route provider से verified नहीं। इसे final fare, driver payout या payment amount नहीं मानना है।
- Fare quote अभी booking row में snapshot के रूप में save नहीं होता। Existing RLS policy customer insert पर `fare_quote IS NULL` मांगती है; सुरक्षित server-side quote-and-book RPC अगला backend task है।
- पुराने service areas में `area_type` NULL है। Admin को हर active area में Hilly/Plain चुनना होगा; तब तक उस क्षेत्र का fare estimate उपलब्ध नहीं होगा।
- Android/Expo end-to-end test नहीं किया गया; केवल source syntax और Supabase schema/RPC privileges जाँचे गए।

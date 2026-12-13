# Devbhoomi Safar — Taxi Fare Quote v29

## इस चरण में पूरा
- Supabase में `quote_taxi_fare(...)` RPC लागू किया गया।
- यह Admin द्वारा बनाए गए active `fare_rules` से hilly/plain और vehicle category के अनुसार दर चुनता है।
- Base fare, distance charge, waiting, रात 10 बजे से सुबह 6 बजे तक night charge, toll, parking और permit को जोड़कर INR estimate लौटाता है।
- RPC केवल authenticated users चला सकते हैं; कोई direct table write नहीं होता।
- Expo `src/services/backend.js` में `quoteTaxiFare()` helper जोड़ा गया है।
- Outstation taxi form में vehicle category field जोड़ी गई, ताकि category खाली न रहे।

## जरूरी सीमा / अगला काम
- अभी Customer screen से route distance और hilly/plain area का भरोसेमंद स्रोत जुड़ा नहीं है। इसलिए estimate UI में दिखाने और booking में fare snapshot सेव करने का काम बाकी है।
- Toll, parking और permit अभी input parameters हैं; इनका वास्तविक स्रोत/व्यवस्थापन अगली integration में जोड़ना है।
- इस RPC को वास्तविक authenticated customer session और configured fare rules के साथ end-to-end test करना बाकी है।
- कोई अनुमानित किराया या hard-coded rate ग्राहक को नहीं दिखाया जाएगा।

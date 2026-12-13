# v307 – Local Auto और Bike/Scooter शुरुआती Admin दरें

- Auto: केवल Local, मैदानी क्षेत्र; शुरुआती दर ₹15/km.
- Bike और Scooter: केवल Local; मैदानी ₹8/km, पहाड़ी ₹10/km (मैदानी से ₹2 अधिक).
- Auto के लिए पहाड़ी क्षेत्र और Outstation quote server-side अस्वीकार होंगे.
- Bike/Scooter के Outstation quote server-side अस्वीकार होंगे.
- दरें `fare_rules` में Admin-managed हैं; मौजूदा Admin Fare Management edit/save flow से बदली जा सकती हैं.
- Base Fare, Minimum Fare, Waiting और Night Charge के शुरुआती मान इस migration में 0 हैं; Admin इन्हें Fare Management में सेट कर सकता है.
- इस migration को Live Supabase पर लागू किए बिना rates production में सक्रिय नहीं होंगे.

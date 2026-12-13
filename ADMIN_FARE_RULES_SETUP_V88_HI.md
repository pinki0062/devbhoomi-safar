# Admin Fare Rules Setup — v88

## इस अपडेट में
- Admin Fare Rules सूची पर कुल, Active और Inactive नियमों की स्थिति दिखाई जाती है।
- कोई Active Rule न होने पर Taxi Fare Quote पर असर की स्पष्ट चेतावनी दिखाई जाती है।
- Fare Rule फॉर्म में Hilly/Plain चयन और Scooter/Bike/Car/Auto quick-select जोड़ा गया है।
- Vehicle Category को Driver के Vehicle Registration में इस्तेमाल किए गए नाम से बिल्कुल मिलाने की सूचना दी गई है; जरूरत पर category manually भी बदली जा सकती है।
- Base Fare, Per KM, Waiting और Night charge का अर्थ स्पष्ट किया गया है।
- Active करने पर समान terrain + vehicle category का पुराना Active Rule backend RPC द्वारा inactive किया जाता है।

## Supabase
- मौजूदा `admin_list_fare_rules()` और `admin_save_fare_rule(...)` RPC इस्तेमाल किए जाते हैं।
- दोनों RPC पहले से `fare_management` permission जाँचते हैं। Save RPC Audit Log भी लिखता है।
- इस UI बदलाव के लिए नई DB migration की जरूरत नहीं है।
- इस चरण में कोई किराया या terrain अनुमान से नहीं डाला गया। Live audit में 91 Active Service Areas में terrain खाली और Fare Rules शून्य थे।

## ध्यान दें
Fare engine का मौजूदा schema Base, Per KM, Waiting और Night दरें रखता है। Toll/Parking/Permit जैसे अतिरिक्त शुल्क के लिए अलग schema/flow की समीक्षा आवश्यक होगी; इस अपडेट में उन्हें जोड़ने का दावा नहीं किया गया है।

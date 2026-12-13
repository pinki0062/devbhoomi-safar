# Admin Fare Coverage Matrix — v109

## क्या जोड़ा गया
- Admin के Fare Management list में Hilly और Plain दोनों Terrain के लिए Scooter, Bike, Car, Auto और Taxi के 10 संयोजनों की Coverage Matrix जोड़ी गई।
- हर संयोजन में Active नियमों की संख्या, Inactive नियमों की संख्या और Missing स्थिति दिखाई जाती है।
- Matrix का Refresh बटन मौजूदा secure `admin_list_fare_rules` RPC से नवीनतम नियम लाता है।
- Coverage प्रतिशत/कुल 10 संयोजनों के आधार पर दिखता है।
- Auto के बारे में UI स्पष्ट करता है कि Local Auto केवल Admin-enabled Service Areas में उपलब्ध होगा।

## सुरक्षा और डेटा
- कोई नया Fare Rule नहीं बनाया गया और कोई किराया राशि नहीं भरी गई।
- कोई Service Area Terrain अनुमान से नहीं बदला गया।
- Supabase schema/RPC में इस UI-only milestone के लिए कोई बदलाव आवश्यक नहीं था।
- Fare Rule पढ़ने के लिए मौजूदा permission-checked `admin_list_fare_rules` RPC उपयोग होता है।

## Live स्थिति (30 Nov 2026)
- Active Fare Rules: 0
- Hilly/Plain × 5 Vehicle Categories: 0/10 Active
- Active Service Areas: 91; Terrain अभी भी 91/91 क्षेत्रों में unclassified है।
- Driver/Vehicle वास्तविक रिकॉर्ड नहीं हैं; कोई नकली डेटा नहीं जोड़ा गया।

## अगला कदम
Admin को वास्तविक स्थानीय भूगोल के अनुसार Service Areas की Hilly/Plain पुष्टि करनी होगी और स्वीकृत किराया नीति के अनुसार Fare Rules भरने होंगे।

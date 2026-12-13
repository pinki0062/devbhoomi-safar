# Devbhoomi Safar v108 — Taxi Minimum Fare

## क्या बदला
- Admin Fare Management में `Minimum Fare` field जोड़ी गई।
- Fare Rule list में Base, Minimum, Per KM, Waiting और Night charges दिखते हैं।
- Fare category picker में Taxi भी जोड़ा गया; Driver registration में Scooter, Bike, Car, Auto और Taxi उपलब्ध हैं।
- Supabase `fare_rules.minimum_fare` column (INR) default 0 और non-negative validation के साथ जोड़ा गया।
- `admin_save_fare_rule` का नया 10-argument overload minimum fare save करता है। पुराना 9-argument overload पुराने app builds के लिए minimum fare 0 के साथ रखा गया है।
- `quote_taxi_fare` पहले base + distance + waiting + night subtotal निकालता है, फिर जरूरत होने पर minimum-fare adjustment जोड़ता है। Toll, parking और permit इसके बाद जुड़ते हैं। Quote JSON में `minimum_fare` और `minimum_fare_adjustment` भी मिलते हैं।

## सुरक्षा और व्यवहार
- Fare save अब भी `fare_management` Admin permission के पीछे है; SECURITY DEFINER और fixed search_path कायम हैं।
- Fare Quote केवल login और चुने हुए area/vehicle के active fare rule पर चलता है।
- किसी भी locality का terrain नहीं बदला और कोई fare rate नहीं भरा/activate नहीं किया। सभी मौजूदा records के लिए minimum_fare default 0 है, जिससे पुराने fare behavior में बदलाव नहीं आता जब तक Admin नई value न दे।
- Existing `admin_list_fare_rules()` returns full `fare_rules` rows, इसलिए नई field उसी response में उपलब्ध है।

## Expo बदलाव
- Admin fare form में Minimum Fare input और validation।
- Fare list/edit screen में Minimum Fare value।
- Backend RPC payload में `p_minimum_fare`।

## बाकी
- Actual business-approved rates और 91 localities की Hilly/Plain classification Admin/Owner से confirm होनी बाकी है।
- Live quote end-to-end test के लिए कम-से-कम एक verified terrain और Admin-approved active fare rule आवश्यक है।

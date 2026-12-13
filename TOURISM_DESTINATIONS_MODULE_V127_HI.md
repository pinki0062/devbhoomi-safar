# Devbhoomi Safar v127 — Tourism Destinations Module

## उद्देश्य
गढ़वाल और कुमाऊँ के पर्यटन स्थलों के लिए Taxi Service Areas और Tour Packages से अलग कैटलॉग बनाया गया है। इससे मंदिर, झील, ट्रेक, ग्लेशियर, घाटी, वन्यजीव क्षेत्र, ऐतिहासिक स्थल और पर्यटन गाँव अलग-अलग श्रेणियों में रखे जा सकेंगे।

## Supabase
- नई टेबल: `public.tourism_destinations`
- RLS enabled.
- Public/Customer read: केवल `status = 'published'` रिकॉर्ड।
- Admin CRUD: `private.admin_has_permission('tourism_management')` के जरिए। Admin Owner को helper के अनुसार पूर्ण अनुमति मिलती है; Operator को `tourism_management` permission देनी होगी।
- `anon` और `authenticated` के लिए table privileges revoke करके केवल आवश्यक SELECT/CRUD grants दिए गए; अतिरिक्त default grants हटाए गए।
- Indexes: मंडल/जिला और public browse के लिए।
- Duplicate रोकने के लिए `(district, slug)` unique constraint।

## मुख्य fields
`name`, `slug`, `mandal`, `district`, `locality`, `category`, `terrain`, `description`, `altitude_m`, `road_access`, `trek_distance_km`, `latitude`, `longitude`, `image_path`, `source_url`, `status`, timestamps.

## प्रारंभिक रिकॉर्ड
- सेम मुखेम नागराज मंदिर — टिहरी गढ़वाल, गढ़वाल, Hilly, मंदिर, Published.
- ऊँचाई/ट्रेक दूरी प्रारंभिक विवरण हैं; ऐप में सार्वजनिक यात्रा-निर्देश देने से पहले स्थानीय/आधिकारिक स्रोत से पुनः सत्यापित करें।

## App integration
- Admin menu: Tourism Destinations.
- Operator permission option: `tourism_management`.
- Admin list, add/edit form, mandal/category/terrain selection, publish/draft action.
- Backend helpers: `getAdminTourismDestinations`, `saveAdminTourismDestination`, `setAdminTourismDestinationStatus`.

## सीमाएँ / अगला काम
- यह v127 Admin catalog और database foundation है। Customer-facing Tourism browsing/search screen, destination photos/storage workflow, map pin selection, and full 13-district seed list अगले चरण में जोड़े जाएँगे।
- `tourism_management` Operator permission को Admin Operator account में Owner द्वारा assign करना होगा।
- Database schema live project पर SQL से लागू किया गया और record/RLS verify किया गया। Migration file repository में रखी है; live migration-history registration अलग से reconcile करनी होगी।
- APK अभी नहीं बनाया गया है।

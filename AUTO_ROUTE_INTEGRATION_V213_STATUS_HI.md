# Devbhoomi Safar v213 – Route Geometry Contract & Stops Consistency

## इस ZIP में किए गए बदलाव
- Edge Function route response में `geometry` नाम से road-route coordinates आते हैं। App का maps service पहले गलत field `routeGeometry` पढ़ रहा था; अब `geometry` को सही तरह `routeGeometry` में map करता है।
- Route calculation के बाद coordinates `form.route_geometry` में भी रखे जाते हैं, ताकि आगे Map renderer इन्हें उपयोग कर सके।
- Outstation और Personal Taxi दोनों में Stops के लिए समान अधिकतम 2 की UI/submit validation लागू की गई।
- Route calculation और booking payload दोनों में Stops की सूची दोनों booking screens से भेजी जाती है।

## अभी अधूरा
- स्क्रीन पर वास्तविक Map tile और road polyline renderer अभी नहीं जोड़ा गया है। Coordinates अब ऐप तक सही field में पहुँचते हैं, पर उन्हें Map पर draw करने वाला component बाकी है।
- Stop autocomplete/details lookup अभी नहीं जोड़ा गया; Stop address text ORS geocoding / Google Routes को भेजा जाता है।
- ORS secret की live availability और Android device पर end-to-end test अभी नहीं हुआ।
- APK build नहीं किया गया।

## सुरक्षा / सावधानी
- Existing project structure और Supabase backend को बदले बिना केवल root `App.js` और `src/services/maps.js` में बदलाव किए गए।
- `v18work/` पुराना duplicate workspace है; active root app files को update किया गया।

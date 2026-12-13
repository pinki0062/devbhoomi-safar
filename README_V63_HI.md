# Devbhoomi Safar v63 – Driver Background Taxi Location

## v63 में बदलाव
- Driver की active taxi ride के लिए Android background location task जोड़ा गया।
- Driver स्पष्ट पुष्टि के बाद foreground और background location permission देता है।
- Android location foreground service notification दिखती है ताकि Driver को location sharing चालू होने की जानकारी रहे।
- Location updates Supabase के सुरक्षित `driver_update_taxi_live_location` RPC से भेजे जाते हैं।
- Background task हर location event पर जाँचता है कि ride अभी उसी Driver की `driver_arriving` या `ongoing` स्थिति में है। Ride समाप्त/रद्द/अनअसाइन होने पर अगली update पर task बंद हो जाता है।
- Booking completed/cancelled होने पर database trigger उस booking की आखिरी live-location row मिटा देता है।
- Driver स्वयं Stop दबाकर भी sharing बंद कर सकता है।

## जरूरी सीमाएँ और अगला परीक्षण
- Background location के लिए नया Android Development Build जरूरी है; Expo Go और Snack में Android TaskManager background execution उपलब्ध नहीं है।
- Android 11+ में Background Location अनुमति देने के लिए सिस्टम Settings स्क्रीन खुल सकती है; वहाँ उपयुक्त Allow all the time अनुमति देनी होगी।
- फोन का Location/GPS चालू होना चाहिए। Battery saver, OEM power management, force-stop, network loss और OS restrictions updates रोक या देर कर सकते हैं। App को force-stop करने के बाद Android उसे अपने-आप location event से restart नहीं करता।
- 10 सेकंड का interval एक requested target है, OS द्वारा guaranteed delivery interval नहीं।
- इस release में Android native build/real device verification अभी नहीं किया गया है। Android testing को तय योजना के अनुसार अंतिम चरण में किया जाएगा।
- Google Play पर publish करने से पहले background location और location foreground service permissions के लिए Play policy disclosure/declaration और review requirements जाँचें।
- iOS configuration keys रखी गई हैं, लेकिन iPhone background tracking को अलग से build/test करना बाकी है।

## Database
Migration `taxi_location_auto_stop_and_cleanup_v63`:
- `driver_check_taxi_location_share_active(uuid)` – authenticated Driver की ride sharing eligibility जाँचता है।
- `trg_clear_taxi_location_after_ride_end` – booking completed/cancelled होने पर stored live location हटाता है।

## Dependency
- `expo-task-manager ~56.0.25` (Expo SDK 56 compatible version)

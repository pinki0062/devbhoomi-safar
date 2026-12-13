# Devbhoomi Safar v212 – Route Stops UI Update

## इस अपडेट में
- मौजूदा Expo ऐप को ही जारी रखा गया है; नया प्रोजेक्ट नहीं बनाया।
- Outstation और Personal Taxi फॉर्म में दो वैकल्पिक इनपुट जोड़े: Stop 1 और Stop 2।
- खाली Stop बुकिंग के साथ नहीं भेजे जाते। भरे हुए Stops `google-maps-proxy` Edge Function को `stops: [{ address }]` के रूप में भेजे जाते हैं।
- Local Taxi और Sharing Taxi फॉर्म में Stops नहीं दिखाए जाते।
- Hindi और English दोनों लेबल जोड़े गए।
- Backend RPC की अधिकतम 2 Stops सीमा v211 में लागू की गई थी; इस UI बदलाव में वही सीमा रखी गई है।

## अभी बाकी
- GPS से Pickup auto-detect और editable address.
- Pickup/Drop/Stop autocomplete और selected place coordinates.
- Automatic map screen, route line/geometry display और live distance/time preview.
- ORS secret availability और end-to-end booking verification.
- Android EAS build तथा device testing.

यह ZIP अभी APK नहीं है और ऊपर लिखी शेष सुविधाओं को पूरा हुआ नहीं माना जाए।

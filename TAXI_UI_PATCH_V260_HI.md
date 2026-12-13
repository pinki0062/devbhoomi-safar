# Devbhoomi Safar v260 – Taxi UI patch (Hindi)

आधार: v258-RC-Latest-Document-Gate source.

इस patch में:
- Outstation Personal में एक ही vehicle selector रखा: Max / Bolero, Sedan, SUV / MUV, 7 Seater, Tempo Traveller.
- Local Taxi में local vehicle choices अलग रखीं: Scooter, Bike, Car, Auto.
- Driver vehicle registration में पाँच outstation vehicle categories जोड़ीं और backend category validation अपडेट किया।
- Outstation screen का तकनीकी heading “GPS और Route दूरी” बदलकर “यात्रा की जानकारी” किया।
- Driver vehicle registration form में दोहराया हुआ Fuel Type selector हटाया।
- Sharing trip के लिए approved outstation categories का filter अपडेट किया।
- Existing route calculation / Google Maps components को नहीं बदला।

महत्वपूर्ण शेष काम:
- Driver द्वारा vehicle-wise Plain/Hill per-km rate save करना और server-side quote/booking में लागू करना अभी इस patch में शामिल नहीं है। इसके लिए DB migration + secure fare RPC + UI wiring + integration tests जरूरी हैं।
- Date/time picker सुधार, custom vector icons, duplicate screen-wide audit, OTP/GPS/Maps end-to-end tests अभी बाकी हैं।
- इस ZIP से APK build या live Supabase migration नहीं चलाई गई।

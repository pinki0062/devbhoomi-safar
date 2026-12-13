# Devbhoomi Safar v254 — Driver RC Photo Intake

## इस संस्करण में
- Driver Documents में Vehicle RC के लिए Camera और Gallery दोनों विकल्प जोड़े गए हैं।
- RC फोटो मौजूदा `driver_documents` / `driver-documents` private storage workflow से Pending review में जाती है।
- Admin के Pending Vehicle Review में संबंधित Driver की नवीनतम RC फोटो खोलने का विकल्प जोड़ा गया है।
- RC document को Admin द्वारा Approved किए बिना मौजूदा `admin_verify_driver_vehicle_rc_capacity` RPC Passenger Capacity approve नहीं करता।
- Android `versionCode` को 254 किया गया है।

## अभी लागू नहीं / टेस्ट बाकी
- Google ML Kit Text Recognition की Native Android dependency इस ZIP में शामिल नहीं है।
- Registration Number और Seating Capacity का Offline OCR अभी नहीं चलता।
- Android native build, camera/gallery device test, Supabase Admin signed-URL permission test और end-to-end capacity approval test नहीं हुए हैं।
- इसलिए इसे OCR-complete या APK-tested release न मानें।

## सुरक्षा
- OCR result को Approved Capacity नहीं माना जाएगा। Admin RC देखकर Capacity दर्ज करेगा; मौजूदा server-side RPC RC document approved होने और Admin permission होने पर ही `vehicles.seats` तथा `rc_passenger_capacity` अपडेट करता है।
- Maps, OTP, GPS और अन्य panels में जानबूझकर कोई बदलाव नहीं किया गया।

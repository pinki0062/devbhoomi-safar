# Devbhoomi Safar v184 — Parcel Photo Upload

## इस Checkpoint में
- Customer Parcel Booking Form में वैकल्पिक फोटो चुनने का विकल्प जोड़ा गया।
- फोटो JPG/PNG/WEBP और अधिकतम 5 MB तक सीमित है।
- फोटो `parcel-private` नाम के private Supabase Storage bucket में User ID folder के अंतर्गत अपलोड होती है।
- फोटो का storage path `parcel_bookings.parcel_details.photo_path` में सहेजा जाता है।
- Booking insert विफल होने पर अपलोड की गई फोटो हटाने का cleanup जोड़ा गया।
- Storage policies ग्राहक को केवल अपने parcel photo पढ़ने/अपलोड करने देती हैं; `booking_management` permission वाला Admin पढ़ सकता है।
- `parcel_bookings.delivered_at` और `delivery_proof_path` additive fields जोड़े गए हैं ताकि आगे delivery proof workflow बनाया जा सके।

## Live Supabase
Migration `parcel_private_photo_and_delivery_proof_fields` project `azxlgjqxhncamdykdzjn` पर सफलतापूर्वक लागू हुई।

## Validation
- `src/services/backend.js`: `node --check` सफल।
- `App.js`: TypeScript `transpileModule` JSX diagnostics 0।
- ZIP integrity check सफल।

## अभी पूर्ण नहीं
- Tour Package gallery/photo upload और Admin photo review अभी लागू नहीं है।
- Parcel delivery proof capture और delivered status को अधिकृत delivery agent/Admin से जोड़ने का workflow अभी लागू नहीं है। केवल schema fields तैयार हैं।
- Parcel service live enable नहीं की गई; fare estimate/dispatch workflow और वास्तविक परीक्षण बाकी हैं।
- Device E2E, Android build और APK परीक्षण बाकी हैं।

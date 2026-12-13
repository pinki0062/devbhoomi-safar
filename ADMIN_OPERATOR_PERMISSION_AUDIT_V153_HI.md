# Devbhoomi Safar – Admin Operator Permission Audit v153

तारीख: 01 दिसंबर 2026

## मिला हुआ mismatch
Admin UI में service_area_management, tourism_management और tour_operator_verification permissions चुनी जा सकती थीं, लेकिन live `owner_upsert_operator` allowlist में ये सभी keys नहीं थीं। इसलिए save करने पर `Unknown permission` error हो सकता था। UI में finance और security_deposit_manage जैसी server-side permission keys चुनने का विकल्प भी नहीं था।

## सुधार
- Live `owner_upsert_operator` और legacy `admin_owner_upsert_operator` allowlists align की गईं।
- App.js Operator permission list में finance, security_deposit_manage और payment_reports जोड़े।
- अनुमत keys: driver_verification, hotel_verification, hotel_media_review, hotel_support, booking_management, complaints, advertisements, fare_management, service_area_management, tourism_management, tour_operator_verification, reports, finance, security_deposit_manage, payment_reports.
- Owner-only authorization, registered-user check, Owner account protection, audit log और operator active control बरकरार।
- मौजूदा Operator के permissions अपने आप नहीं बदले; live account का permission_set खाली ही रखा गया। कोई अधिकार स्वतः प्रदान नहीं किया।

## Verification
Live function definitions और permission catalog फिर पढ़कर verify करने हैं। कोई वास्तविक operator permission grant या login/UI test नहीं किया गया।

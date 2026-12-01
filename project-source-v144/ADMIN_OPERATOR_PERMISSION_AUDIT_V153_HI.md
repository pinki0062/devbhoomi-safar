# Devbhoomi Safar – Admin Operator Permission Audit v153

तारीख: 01 दिसंबर 2026

Admin UI में service_area_management, tourism_management और tour_operator_verification permissions चुनी जा सकती थीं, लेकिन live owner_upsert_operator allowlist में ये keys नहीं थीं। Save पर Unknown permission error आ सकता था। UI में finance, security_deposit_manage और payment_reports चुनने का विकल्प भी नहीं था।

सुधार: live owner_upsert_operator और legacy admin_owner_upsert_operator allowlists align की गईं। App.js में finance, security_deposit_manage और payment_reports विकल्प जोड़े गए। अनुमत सूची: driver_verification, hotel_verification, hotel_media_review, hotel_support, booking_management, complaints, advertisements, fare_management, service_area_management, tourism_management, tour_operator_verification, reports, finance, security_deposit_manage, payment_reports.

Owner-only check, registered-user validation, Owner protection और audit logging बरकरार हैं। मौजूदा Operator का permission_set खाली ही रखा गया; कोई access स्वतः grant नहीं हुआ। Live data में एक active Owner और एक active Operator है।

ZIP integrity passed; backend JS syntax check passed. App.js JSX parse was not run because the archive has no @babel/parser dependency. No authenticated UI/E2E test or permission assignment was performed.
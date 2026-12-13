# Hotel Support Chat और Admin Permission Audit — v150

तारीख: 01 दिसम्बर 2026

## Live database से पुष्टि

- `hotel_support_threads` पर Owner के लिए SELECT और INSERT policy है; UPDATE policy केवल `private.admin_has_permission('hotel_support')` वाले Admin के लिए है।
- `hotel_support_messages` पर Owner/Admin read policy और thread-owner/Admin insert policy है। Message insert के लिए thread `open` होना जरूरी है।
- `hotel_support_messages` या `hotel_support_threads` पर `updated_at` refresh करने वाला कोई user-defined trigger नहीं मिला।
- ऐप के `sendHotelSupportMessage()` में message insert के बाद `hotel_support_threads.updated_at` को सीधे UPDATE किया जाता है, लेकिन Owner को उस UPDATE की RLS अनुमति नहीं है। उस UPDATE का error भी code में check नहीं होता। इसलिए Owner का message insert हो सकता है, लेकिन thread sorting timestamp पुराना रह सकता है।

## सुरक्षित निष्कर्ष / प्रस्तावित सुधार

इसका स्थायी समाधान database-side trigger या सीमित SECURITY DEFINER RPC है, जो message insert के बाद संबंधित thread का `updated_at` server-side refresh करे। Trigger/RPC में fixed `search_path`, thread ownership/permission boundary और auditability रखनी होगी। इस audit चरण में live database में कोई DDL या policy बदलाव नहीं किया गया।

## अन्य security checks

इन Admin RPCs के लिए live catalog में `anon` execute = false और `authenticated` execute = true मिला; functions में Admin permission checks/security definer मौजूद हैं:
- `admin_update_parcel_booking`
- `admin_set_driver_status`
- `admin_set_hotel_document_status`
- `admin_set_tour_package_status`
- `admin_list_tour_packages`, `admin_save_tour_package`

`create_tour_booking` भी authenticated-only execute है और function में `auth.uid()` login check तथा approved/active package lookup है। Payment processing इस चरण में नहीं बदली गई।

## इस चरण में क्या नहीं किया

- कोई live migration / RLS policy edit नहीं।
- कोई test booking, test message या user E2E test नहीं।
- कोई payment gateway integration नहीं।

## अगला सुधार

Owner chat thread timestamp के लिए reviewed DB migration/RPC तैयार करना; उसके बाद Storage bucket policies और Admin Operator permission matrix का शेष audit करना।

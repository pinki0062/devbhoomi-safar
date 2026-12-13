# Devbhoomi Safar v115 — Driver Service Area, Online Gate & Ride Matching

## क्या बदला
- Driver के अपने `service_areas` चयन को effective coverage माना जाता है; Admin का `admin_service_areas` hard upper-bound है।
- Admin ने area allocation किया हो तो Driver picker में केवल वही Active localities दिखाई जाती हैं।
- Online होने से पहले Driver approval, कम-से-कम एक Active approved vehicle, Driver द्वारा Save किया गया कम-से-कम एक Active Service Area और Admin allocation सीमा की जाँच होती है।
- Driver Approval के समय भी कम-से-कम एक Driver-selected Active Service Area अनिवार्य है।
- Open Ride feed और Ride accept दोनों में Driver के saved areas, Admin boundary, Active locality और booking snapshot का District + Locality match होता है।
- Driver UI में Admin allocation और Driver selection अलग-अलग दिखते हैं।
- Uttarakhand के सभी 13 districts का district picker बना हुआ है; जिले या terrain अपने-आप अनुमान से नहीं बदले गए।

## Supabase
- `driver_set_online(boolean)`
- `driver_list_open_taxi_bookings()`
- `driver_accept_taxi_booking(uuid)`
- `admin_set_driver_status(uuid,text,text)`
- `admin_get_driver_approval_checklist(uuid)`
- `driver_list_available_service_areas()`
- Migration files v115, v115a, v115b included.
- All updated RPCs require authenticated execution; anonymous execution revoked.

## Verification / limits
- Supabase function definitions and authenticated/anon EXECUTE privileges checked.
- Live Service Areas verified: 13 districts, 91 active localities. Terrain remains unclassified (0) and was not guessed.
- No driver test records were created. End-to-end booking/driver acceptance cannot be claimed until real approved drivers, vehicles and bookings exist.
- Expo Snack is not automatically updated by this ZIP.

# Devbhoomi Safar – Taxi Auto & Driver Integration v30

## इस चरण में
- `bookings` में Auto booking केवल तभी स्वीकार होगी जब pickup text किसी active `service_areas.locality` से match करे और उस area में `local_auto_enabled=true` हो।
- Driver केवल Admin approval और online status के बाद open rides देख सकता है।
- Ride accept RPC transaction/row-lock के साथ pending booking को एक ही driver को assign करता है।
- Vehicle category match के बिना driver ride accept नहीं कर सकता।
- Admin द्वारा driver approve करने पर उसके registered vehicles active होते हैं; reject/suspend करने पर vehicles inactive और driver offline होता है।
- Driver app में Online/Offline, Refresh ride requests और Accept Ride controls जोड़े गए।

## महत्वपूर्ण सीमा
Auto area matching अभी pickup address text में locality substring खोजता है। यह GPS geofence / place-ID validation नहीं है; production में route/geocoding आधारित locality resolution जोड़ना बाकी है।

## अभी बाकी
- वास्तविक map route distance और area type detection
- fare quote को customer booking UI और fare snapshot में जोड़ना
- driver ride status (arriving/ongoing/completed), location sharing और earnings
- sharing taxi RPC के 2-hour rule और seat concurrency का end-to-end audit
- authenticated Owner/Operator/Customer/Driver Android tests

## Validation
- Supabase migrations live apply और RPC permissions verify किए गए।
- `App.js` और `src/services/backend.js` पर Node syntax checks चलाए गए।
- Full Expo Android build इस environment में नहीं चलाया गया।

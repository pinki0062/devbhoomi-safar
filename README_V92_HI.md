# Devbhoomi Safar v92 — Taxi Live Location Privacy

## इस अपडेट में
- Driver के Stop Location Sharing action पर background GPS task बंद होता है।
- उसी Driver की assigned booking के लिए सुरक्षित Supabase RPC पुरानी location row हटाता है।
- Stop action का audit log रिकॉर्ड होता है।
- किसी दूसरे Driver की booking या location row हटाने की अनुमति नहीं है।
- Booking Completed/Cancelled होने पर मौजूदा cleanup trigger पहले की तरह location row हटाता है।

## Supabase
Migration: `20261130210000_driver_stop_taxi_location_privacy_v92.sql`

## Expo
`src/services/backend.js` में `stopTaxiLiveLocationSharing` helper जोड़ा गया है। `App.js` का Stop Location Sharing flow अब local background tracking बंद करने के साथ server-side location row भी हटाता है।

## सीमाएँ
- वास्तविक Android GPS और Customer device के बीच End-to-End परीक्षण के लिए अनुमति प्राप्त Driver device, Customer account और active ride आवश्यक हैं।
- Location sharing Driver के स्पष्ट action और Android location permissions पर निर्भर है।

# Devbhoomi Safar — Sharing Taxi v34 (Hindi)

## इस अपडेट में
- Driver केवल Admin-approved और Online होने पर Sharing Trip publish कर सकता है।
- Trip publish करने का समय departure से कम-से-कम 2 घंटे आगे होना चाहिए।
- सीटों की संख्या registered active vehicle की capacity से अधिक नहीं हो सकती।
- Customer केवल scheduled trip में, departure से कम-से-कम 2 घंटे पहले और उपलब्ध सीटों के भीतर booking कर सकता है।
- Seat reservation एक atomic database UPDATE है; concurrent booking उपलब्ध सीटों से अधिक सीट नहीं ले सकती।
- Customer UI 1–12 seats validation, उपलब्ध सीटें और successful booking के बाद refresh दिखाता है।
- Expo trip list अब वास्तविक DB status `scheduled` filter करता है (पहले गलत `open` था)।

## लागू की गई Supabase migration
`supabase/migrations/20261130_sharing_taxi_driver_eligibility_and_two_hour_guard_v34.sql`

Live RPC: `create_sharing_trip`, `book_sharing_seats`। दोनों `authenticated` को execute की अनुमति देते हैं; `anon`/`PUBLIC` को नहीं।

## अभी बाकी
- Android पर दो अलग customer accounts से simultaneous seat booking test।
- Sharing booking cancellation policy / refund workflow का end-to-end test।
- Customer की Sharing Booking History UI और Driver trip lifecycle UI का पूर्ण परीक्षण।
- Payment integration बाद में، جیسا کہ project plan میں طے ہوا ہے۔

यह source update और database function verification है; इसे production end-to-end test न समझें।

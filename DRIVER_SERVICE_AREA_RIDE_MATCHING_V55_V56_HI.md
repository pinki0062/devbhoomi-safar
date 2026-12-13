# Devbhoomi Safar — Driver Service Area Ride Matching (v55–v56)

- Driver ko Online hone ke liye approved profile, kam-se-kam ek active approved vehicle aur ek effective service area chahiye.
- Open taxi booking list ab sirf un bookings ko dikhati hai jinke pickup text mein driver ke active assigned locality ka naam match hota hai.
- Booking accept RPC pickup locality ko dobara server-side validate karta hai; app filter ko bypass karke doosre area ki ride accept nahi ki ja sakti.
- v56 mein `driver_profiles.admin_service_areas` alag field hai. Admin assignment non-empty ho to ride matching mein Admin allocation ko preference milti hai. Driver preferences us allocation ke bahar expand nahi ho sakti.
- Admin allocation clear karne par driver ke saved preferences phir effective ho sakte hain.
- Admin assignments ke baad Driver Offline hota hai; use approved profile/vehicle ke saath dobara Online hona hoga.
- Locality matching pickup text ke andar active `service_areas.locality` substring par aadharit hai. Yeh exact geospatial radius matching nahi hai; maps/GPS-based boundary matching future integration hai.
- Backend RPCs preserve authentication and permission checks. Manual end-to-end ride test with two real accounts is still pending.

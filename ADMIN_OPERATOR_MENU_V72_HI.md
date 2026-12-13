# Admin Operator Menu — v72

Operator को केवल वही menu sections दिखते हैं जिनकी permission Owner ने दी है:
- Driver verification: approvals, driver documents, vehicle review
- Hotel verification: approvals, hotel documents
- Hotel media review: hotel photo review
- Hotel support: support chat
- Booking management: bookings, tour packages, parcel bookings
- Complaints: complaints
- Advertisements: ads
- Fare management: fares
- Service area management: service areas
- Reports / payment reports: reports and user summary access

Owner के लिए पूरा Admin menu खुला रहता है। Unauthorized account को Admin panel प्रवेश नहीं मिलता। Backend authorization फिर भी प्रत्येक RPC/RLS पर लागू रहती है।

# Devbhoomi Safar v120 — Sharing Taxi Notifications, Emergency Penalty और Partner Security Deposit

## लागू किए गए बदलाव

### Sharing Taxi Notifications
- Notifications table में `entity_type`, `entity_id`, `metadata` जोड़े गए ताकि notification संबंधित booking/trip को संदर्भित करे।
- नई Sharing Booking पर Driver और Passenger दोनों को in-app notification।
- Trip Started और Completed पर प्रत्येक confirmed Passenger को notification।
- Passenger द्वारा booking cancel करने पर Driver और Passenger दोनों को notification।
- Driver emergency cancellation पर confirmed passengers को trip-cancel notification और Driver को penalty summary notification।
- App notification में संबंधित Sharing Booking/Trip खोलने का action: Customer की Booking History या Driver की Sharing Trips सूची।

### Driver Emergency Cancellation Penalty
- Generic driver status RPC अब `cancelled` स्वीकार नहीं करता।
- Driver को `driver_cancel_sharing_trip_emergency(trip_id, reason)` इस्तेमाल करना होगा; reason आवश्यक है।
- केवल approved Driver अपनी future scheduled Sharing Trip cancel कर सकता है।
- Penalty = cancellation के समय सभी `confirmed` Sharing Bookings की कुल `amount` का 70%।
- पहले Driver Security Deposit balance से deduction; शेष `penalty_outstanding` के रूप में रिकॉर्ड।
- Trip record, audit log और financial ledger में reason, total confirmed booking amount, 70% penalty, security deduction और payout due सुरक्षित।
- भविष्य के payout settlement के लिए `apply_driver_penalty_to_payout` RPC: gross payout में से outstanding penalty recover करके net payout लौटाता है। Unique payout reference से duplicate recovery रोकी गई है।

### Driver / Hotel Owner Security Deposit
- `partner_security_settings`: Admin Owner ON/OFF, Driver amount और Hotel Owner amount। Default OFF और amounts ₹0। ON करने पर दोनों amounts शून्य से अधिक होने चाहिए।
- Admin Panel में `Security Deposits` स्क्रीन जोड़ी गई है।
- Driver और Hotel Owner की Admin Approval से पहले, policy ON होने पर verified deposit balance required amount से कम नहीं होना चाहिए।
- Admin Owner वास्तविक payment प्राप्ति जाँचकर Partner User ID, Partner Type, amount और payment reference से deposit verify कर सकता है।
- Verified deposit account balance और immutable financial ledger में दर्ज होता है।
- Partner अपना deposit balance और outstanding penalty status पढ़ सकता है।

## महत्वपूर्ण सीमाएँ / आगे का काम
- Payment Gateway अभी security deposit के लिए auto-integrated नहीं है। फिलहाल Admin Owner payment वास्तव में प्राप्त होने के बाद payment reference के साथ manually verify करता है।
- Driver penalty का security balance हिस्सा तुरंत debit होता है। Security से अधिक शेष रकम payout recovery ledger में रहती है; इसे वास्तविक bank payout से काटने के लिए existing payout/settlement flow में `apply_driver_penalty_to_payout` RPC call जोड़ना होगा। मौजूदा ऐप में पूर्ण payout settlement integration अभी उपलब्ध नहीं है।
- Registration profile draft/application बना सकता है; Security Deposit ON होने पर Admin approval/activation gate deposit verification के बिना आगे नहीं बढ़ेगा।
- Real Passenger/Driver test अभी संभव नहीं: live database में Sharing Taxi trips की संख्या शून्य है।
- Hotel module की मौजूदा functionality में बदलाव नहीं किया गया; केवल approval gate जोड़ा गया।

## Verification
- Supabase migrations v120 तथा follow-up fixes सफलतापूर्वक लागू।
- Driver cancellation, deposit, payout recovery RPCs authenticated-only; anonymous execute बंद।
- App.js और backend.js TypeScript transpile diagnostics: 0 errors।
- Live booking E2E परीक्षण वास्तविक Driver/Passenger accounts और payment gateway के बाद करना होगा।

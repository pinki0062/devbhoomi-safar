# Devbhoomi Safar – Hotel UI / RPC Alignment v145

तारीख: 01 Dec 2026

## इस अपडेट में

1. Customer booking history में Hotel cancellation button अब केवल `booking_status = pending` और `payment_status = pending` पर दिखता है। Confirmed, paid, cancelled, rejected, expired और completed bookings पर यह गलत cancellation action नहीं दिखेगा।
2. Customer history में booking status, payment status और payment method को नए booking-group fields से दिखाया जाता है।
3. Hotel Owner booking list में Confirm/Reject actions केवल pending bookings पर दिखते हैं। Confirmed bookings पर दोनों actions छिपे रहते हैं।
4. `pay_at_hotel` + unpaid pending booking पर Owner Confirm और Reject दोनों देख सकता है।
5. `online` + paid pending booking पर Owner केवल Confirm देखता है; Reject नहीं, क्योंकि online refund flow अलग से आवश्यक है।
6. `online` payment pending होने पर Owner को payment verification की प्रतीक्षा का संदेश दिखता है।

## Backend

यह अपडेट केवल `App.js` के UI gating/status display को बदलता है। Supabase RPCs, database schema, booking data और migration history में कोई बदलाव नहीं किया गया।

## Validation

- TypeScript JSX transpile/parser check: कोई syntax diagnostic नहीं मिला।
- वास्तविक authenticated Customer/Hotel Owner end-to-end testing अभी बाकी है।
- कोई live booking create/cancel/confirm/reject नहीं की गई।

## सुरक्षित रखने की बात

यह v144 source का additive UI patch है। अन्य project files को जस का तस रखा गया है।

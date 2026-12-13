# Hotel Cancellation — V14 Progress

## इस अपडेट में
- Customer Booking History में Hotel booking का status, check-in/check-out, guests, amount और room items दिखाने का UI जोड़ा गया।
- Hotel booking के लिए confirmation dialog के बाद मौजूदा `cancel_hotel_booking` RPC call किया जाता है।
- Cancellation request सफल होने पर सभी booking lists दोबारा fetch होती हैं और status refresh होता है।
- Cancel button completed, rejected, cancelled/canceled और checked_out status पर छिपाया जाता है। Server-side policy अंतिम authority रहेगी।
- User को स्पष्ट बताया जाता है कि refund eligibility/amount cancellation policy और payment status पर निर्भर है; UI refund होने का झूठा दावा नहीं करता।

## जरूरी backend dependency — अभी verify नहीं
`src/services/backend.js` पहले से `cancel_hotel_booking(p_group_id)` RPC call करता है, लेकिन इस ZIP की `supabase/migrations` में इस function की definition नहीं मिली। इसलिए deployed Supabase में इस RPC का मौजूद होना, ownership check, allowed status transitions, inventory release और audit event behavior verify करना जरूरी है।

## Refund सीमा
इस build में payment gateway/refund provider integration नहीं है। Cancellation RPC सफल होने का अर्थ payment refund पूरा होना नहीं है। Refund processing और refund status अलग backend/payment integration में जोड़ना होगा।

## जाँच
- `node --check src/services/backend.js` पास।
- `node --check index.js` पास।
- ZIP integrity check पास।
- JSX/Expo build parser और Expo dependencies इस workspace में install नहीं हैं; App.js का full compile check नहीं हुआ।
- Supabase live RPC और Android cancellation runtime test नहीं हुआ।

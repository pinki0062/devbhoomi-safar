# Devbhoomi Safar v66 — Taxi Finance Report

## इस संस्करण में
- Admin Reports में Taxi Finance Report स्क्रीन जोड़ी गई।
- Report में booking status, pickup/drop, driver/customer नाम, fare quote, final fare और latest payment record status/amount दिखाई देता है।
- Completed rides का gross fare कुल दिखाया जाता है।
- Backend RPC `admin_list_taxi_finance_report()` केवल `payment_reports` permission वाले Admin/Operator को डेटा देती है; Owner को private permission helper के अनुसार अनुमति मिलती है।
- Driver Earnings स्क्रीन को gross completed Taxi fare ही बताया गया है; इसे payout या bank settlement नहीं कहा गया।

## महत्वपूर्ण सीमाएँ
- Commission/driver share, bank payout, settlement ledger और payment gateway अभी लागू नहीं हैं। कोई वास्तविक भुगतान या settlement इस संस्करण में नहीं किया जाता।
- Payment status provider integration और verified webhook के बाद ही भरोसेमंद माना जाएगा।
- Admin Report अधिकतम 500 नवीनतम booking records दिखाती है।

## जाँच
- `node --check App.js` सफल।
- `node --check src/services/backend.js` सफल।
- Supabase migration `admin_taxi_finance_report_v66` सफल।
- वास्तविक payment gateway और bank settlement परीक्षण अंतिम चरण में बाकी।

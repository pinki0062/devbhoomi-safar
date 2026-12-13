# Devbhoomi Safar — Backend जोड़ने की फाइलें

## सबसे जरूरी बात
यह पैक मौजूदा ऐप को हटाता या बदलता नहीं है। `App.js`, `app.json`, `index.js`, assets
और components सुरक्षित रखे गए हैं। इसमें Supabase client और backend service functions
जोड़े गए हैं।

**यह अभी पूरा UI integration नहीं है।** मौजूदा `App.js` इन नई service files को import
नहीं करता, इसलिए केवल ZIP खोलने से OTP या booking buttons live नहीं होंगे। अगला चरण
पुरानी स्क्रीन के साथ इन functions को जोड़ना और Supabase पर test करना है।

## सेटअप
1. `src/services/supabase.js` खोलें।
2. `YOUR_PROJECT_ID` और `YOUR_SUPABASE_PUBLISHABLE_KEY` को अपने Supabase URL और
   publishable key से बदलें। `service_role` या secret key कभी mobile app में न डालें।
3. Supabase में Phone Auth चालू करें और SMS provider configure करें।
4. `npm install` चलाएँ।
5. `npx expo start -c` से app चलाएँ।

## जोड़ी गई backend services
OTP request/verification, profile save, taxi booking insert, approved tour packages,
tour booking RPC, पहले से मौजूद multi-room hotel booking/cancel RPC, parcel booking,
complaint, sharing trip create, sharing seat booking/cancel, customer booking history,
approved hotels और upcoming sharing trips की listing।

## अभी बाकी जाँच/काम
- हर RPC का exact signature और return value Supabase में मिलाना।
- RLS policies और status values जाँचना।
- Hotel RPC के `p_items` JSON का exact format मिलाना।
- Driver document upload, hotel owner inventory screens, admin/operator workflows,
  ads management, payment gateway, maps, push notifications और पूरा end-to-end test।
- Tour booking में `pay_at_hotel` default है; यह online payment नहीं है।

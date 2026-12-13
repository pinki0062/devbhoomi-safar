# Devbhoomi Safar v320 — Sharing Physical Seat Map Integration

## v320 source update
- Android `versionCode` 320; package ID `com.devboomisafar.app` बरकरार।
- Admin menu में **Sharing Seat Layouts** जोड़ा गया। यह `driver_verification` permission से सुरक्षित है।
- Admin केवल Active + Approved + RC-capacity-verified वाहन चुन सकता है और गाड़ी देखकर वास्तविक passenger seat codes, zone, row और position label JSON में दर्ज करता है। Driver seat layout में शामिल नहीं है।
- Layout में passenger seats की संख्या verified RC capacity से अधिक नहीं हो सकती। Admin जरूरत के अनुसार RC capacity से कम passenger seats configure कर सकता है (जैसे वाहन में छह usable passenger seats)।
- नया Sharing Trip तभी publish होगा जब उस वाहन का approved physical layout हो और layout count trip के offered passenger seats के बराबर हो। नया trip immutable seat inventory snapshot बनाता है। पुराने trips में seat numbers अनुमान से backfill नहीं किए जाते।
- Customer seat map server RPC से actual seat inventory पढ़ता है। Booking exact seat codes भेजती है; count-only fallback नहीं है।
- Atomic booking में trip row lock, available seat verification, existing Home Pickup / ₹100 advance flow, notifications और audit trail रखा गया है। Booking flow में Outstation Sharing के लिए 91 Service Area whitelist हटाई गई है; driver/vehicle approval और online checks बरकरार हैं।
- Seat status driver accept पर `confirmed`, reject/customer cancel/fare cutoff पर appropriate release, और departure के बाद non-reusable `closed` handling के साथ sync होता है।
- Realtime publication + authenticated read policy जोड़ी गई है; customer UI seat inventory change पर RPC refresh करती है।
- Front seat +₹10, Middle +₹5, Rear +₹0 surcharge per selected seat दिखाई जाती है और fare cutoff पर base route fare distribution के ऊपर जोड़ी जाती है; driver का total route fare seat premium से कम नहीं होता।
- Pending booking notification अब गलत तरीके से “confirmed” नहीं कहती; driver decision pending स्पष्ट करती है।

## Migration और deployment status
- Migration: `supabase/migrations/20261210000000_sharing_physical_seat_layout_v320.sql`.
- यह v317 open-route migration और वर्तमान v316 Supabase schema पर निर्भर है। इसे production पर लागू नहीं किया गया है।
- Live Supabase project `azxlgjqxhncamdykdzjn` की जाँच में वर्तमान applied migration list v314 पर थी; इसलिए v317 और v320 को applied नहीं माना जा सकता।
- Migration में table/RLS, Admin layout RPCs, trip snapshot trigger, customer seat-map RPC, seat-number booking RPC, booking status sync, fare cutoff surcharge preservation और realtime setup शामिल हैं।
- Production deployment से पहले staging/transactional SQL validation और migration backup/rollback review जरूरी है।

## Tests / Release gate
- `App.js` JSX parse/transpile check: PASS.
- `src/services/backend.js` syntax check: PASS.
- `index.js`, `maps.js`, `supabase.js` syntax checks: PASS.
- `app.json`, `package.json`, `eas.json` JSON parse: PASS.
- ZIP CRC/integrity: PASS.
- Live migration apply: NOT RUN.
- Actual Admin seat-layout save on Android: NOT TESTED.
- Two-customer simultaneous exact-seat booking: NOT TESTED.
- Driver accept/reject + customer cancel + cutoff release on live data: NOT TESTED.
- Realtime across two devices: NOT TESTED.
- Google Maps/OTP/GPS full E2E and Android APK: NOT TESTED / NOT BUILT.

**Green Signal अभी नहीं है। APK build जानबूझकर रोका गया है।**

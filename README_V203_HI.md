# Devbhoomi Safar v203 — Driver Subscription + Google Maps Source Integration

## Driver Subscription
- Driver panel में Subscription screen जोड़ी गई।
- Plans: ₹10 / 1 दिन, ₹59 / 7 दिन, ₹199 / 30 दिन; auto-renew बंद।
- Approved Driver payment request भेज सकता है और अपनी status/payment history देख सकता है।
- Admin Owner panel में Subscription Payment Review है; bank/UPI में पैसा verify करने के बाद ही Admin payment Paid करके subscription activate कर सकता है।
- Driver approval के बाद Admin के अधिकार होने पर 30 दिन का one-time trial शुरू करने का प्रयास होता है।
- Pending/expired subscription नई Taxi Ride accept नहीं कर सकती; पहले से accepted/ongoing ride प्रभावित नहीं होती।
- Customer और Hotel Owner subscription में शामिल नहीं हैं।
- **Payment gateway अभी connect नहीं है।** यह release manual payment verification workflow है; UPI/payment details और gateway checkout जोड़ना बाकी है।

## Google Maps source integration
- `src/services/maps.js` अब Supabase `google-maps-proxy` से Google Places autocomplete, Place Details और Google Routes calls करता है।
- Edge Function source `GOOGLE_MAPS_API_KEY` Supabase secret से पढ़ती है; key Expo app/source में नहीं रखी गई।
- Routes API driving distance/duration और अधिकतम 8 intermediate stops का route देता है।
- Taxi booking server-side Google route distance को `google_maps_server_verified` source के साथ भेजती है।
- Route summary से Google Maps directions app/web खोलने का button जोड़ा गया है।
- Required Google Cloud APIs: Places API (New), Routes API; billing enabled; server key restricted to these APIs.

## Live deployment status
- Driver subscription RPCs were added to connected Supabase project `azxlgjqxhncamdykdzjn` and their existence was verified.
- The Google Maps Edge Function source is updated in this ZIP but **not deployed**: the available Supabase connection cannot inspect or set Edge Function secrets. Before deployment, confirm `GOOGLE_MAPS_API_KEY` exists in Supabase Edge Function Secrets. The connected project currently reports `google-maps-proxy` version 8 ACTIVE; this is the earlier ORS implementation, not the new Google Routes/Places source. Do not use the new Google Maps app source until the function is deployed with the Google secret.
- No Google API request, Android device test, payment collection, or APK build was performed.

## Required next checks
1. Set/verify `GOOGLE_MAPS_API_KEY` in Supabase Edge Function Secrets (never paste it into app source or chat).
2. Deploy the updated `google-maps-proxy` function with JWT verification enabled.
3. Run Android tests for Places suggestions, Place Details, route distance, multi-stop route, taxi booking and fare quote.
4. Configure a payment gateway or publish verified UPI payment instructions before real subscription collections.
5. Test driver request → Admin payment verification → active subscription → expiry blocking.

# Google Maps Setup — Devbhoomi Safar v47

## App-side integration
- Mobile app calls the authenticated Supabase Edge Function `google-maps-proxy`.
- Google key is never embedded in Expo JavaScript or the APK.
- Places API (New): autocomplete + Place Details.
- Routes API: driving distance and duration, using selected coordinates when available.

## Google Cloud steps (Owner action required)
1. Open Google Cloud Console and select/create the project for Devbhoomi Safar.
2. Attach a billing account (Google Maps Platform requires billing for these services).
3. Enable **Places API (New)** and **Routes API**.
4. Create a server API key. Restrict it to these APIs. Keep it private; do not paste it in the app code or public chat.
5. In Supabase Dashboard → Edge Functions → Secrets, add `GOOGLE_MAPS_API_KEY` with that key.
6. Return to the app after the secret is saved.

## Important
- This project does not have access to your Google Cloud account, so it cannot create billing, issue an API key, or enter the secret on your behalf.
- Live results cannot be verified until you complete the owner steps above.
- The proxy requires a logged-in Supabase user (JWT verification enabled).
- Never use a Google key with unrestricted API access in a production app.

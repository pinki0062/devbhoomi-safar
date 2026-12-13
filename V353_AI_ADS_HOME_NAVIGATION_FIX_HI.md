# Devbhoomi Safar v354 — AI Ads और Home Navigation

- Base source: Devbhoomi-Safar-v353-AI-Ads-Home-Button.zip (archive folder originally named devbhoomi-safar-v352).
- Android package ID: com.devboomisafar.app
- Android versionCode: 354 (incremented for this update).
- Preserved existing customer, driver, hotel, admin, taxi, sharing, parcel, maps, OTP and advertisement features.
- Confirmed source includes admin-generate-ad-copy and admin-generate-ad-image Supabase Edge Functions. Both require authenticated Admin Owner/Operator access and server-side OPENAI_API_KEY.
- Added a direct Home button beside Back navigation on every non-home screen. It clears transient Admin login/secret fields before returning Home.
- Updated GitHub Actions source preflight from stale v350 version check to v353 and added AI Ads/Home source checks.
- This is a source update only. It does not prove Edge Function deployment, OpenAI secret configuration, live backend behavior, device navigation, Maps/OTP/GPS, or APK build success.

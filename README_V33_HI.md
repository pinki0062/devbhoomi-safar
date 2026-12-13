# Devbhoomi Safar v33

v32 के ऊपर incremental update. Root `App.js` और `src/` active Expo project हैं; `v18work/` ऐतिहासिक snapshot है।

मुख्य बदलाव: Taxi fare snapshot server-side booking RPC, Driver ride lifecycle buttons, active ride listing, और Admin Service Area terrain edit controls। Supabase migration: `supabase/migrations/20261130_taxi_fare_snapshot_and_driver_ride_lifecycle_v33.sql`.

पहले `src/services/supabase.js` और `.env` में project config/API key जाँचें। Google Maps के लिए `EXPO_PUBLIC_GOOGLE_MAPS_API_KEY` आवश्यक है। Android/Expo runtime test और authenticated end-to-end tests अभी बाकी हैं।

# Devbhoomi Safar — Platform Sync v146 (1 Dec 2026)

## उद्देश्य
मौजूदा v145 source archive, live Supabase और Android Expo configuration के बीच स्पष्ट source-of-truth alignment रखना। यह update किसी customer/owner E2E test या वास्तविक booking को नहीं चलाता। Payment gateway को अभी intentionally pending रखा गया है।

## v146 में source update
- Live Supabase RPC `public.owner_update_room_inventory(uuid,date,integer,numeric)` की exact deployed definition migration archive में जोड़ी गई।
- RPC inventory बढ़ाने/घटाने से पहले confirmed bookings और अभी-valid pending unpaid holds को reserve मानता है।
- Room/date row lock के जरिए owner inventory edit और customer booking creation के बीच serialization guard रखा गया है।
- Migration function grants को स्पष्ट करती है: `authenticated` execute allowed; `anon` और `PUBLIC` execute revoked.
- Existing Expo Android package ID: `com.devbhoomisafar.app`.
- Existing EAS preview profile Android APK और production profile Android App Bundle के लिए configured हैं।
- Existing source remains React Native / Expo; कोई rebuild या main branch overwrite नहीं किया गया।

## Live Supabase verified
- Project `azxlgjqxhncamdykdzjn` is active/healthy (prior live audit).
- `owner_update_room_inventory`: authenticated execute true, anon false, public false.
- Cron job `devbhoomi-hotel-hold-expiry`: active, every minute, command `SELECT public.expire_hotel_booking_holds();`.
- Live hotel data: `DEVBOOMI SAFAR TEST HOTEL` pending approval, one active room, 30 inventory dates. No booking groups were present in the read-only audit.
- No E2E booking was created and no test was requested by user at this stage.

## Platform limitations / sync status
- This archive is the current local source package. Expo Snack workspace has not been directly modified or published by this update; no Expo Snack connector/API is available in the current tools.
- GitHub's source branch has only a partial v144 import. The GitHub connector can commit individual text blobs, but the current workflow cannot transfer this local ZIP/binary archive and its complete source tree to GitHub in one operation. Do not claim full GitHub source sync until verified.
- Payment gateway credentials/provider integration, live payment capture/refunds/webhooks remain pending by user direction.
- Authenticated Customer + Hotel Owner E2E tests are deferred until user says the app is ready; do not ask user to test now.

## Validation
- Preserve existing app and migration files; do not replay the entire migration directory against live Supabase.
- New migration is a source snapshot/alignment of the already-deployed RPC; it is not automatically applied to live DB by creating this archive.
- No service-role key, private credential, OTP, or user password belongs in Expo source or GitHub.

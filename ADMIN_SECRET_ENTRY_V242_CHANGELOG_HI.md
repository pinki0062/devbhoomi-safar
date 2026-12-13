# Devbhoomi Safar – Admin Secret Entry v242 (Source Patch)

## इस पैच में किए गए बदलाव
- Home Screen के नीचे से Admin विकल्प हटाया गया।
- Brand logo पर 2.5 सेकंड के भीतर लगातार 5 taps होने पर Secret Code स्क्रीन खुलती है।
- Secret Code केवल Supabase Edge Function `admin-secret-entry` से verify होगा; APK में कोई code hardcode नहीं है।
- Edge Function signed-in user token को verify करती है और `get_my_admin_access()` से active Owner/Operator role जाँचती है।
- मौजूदा Admin permissions, Owner/Operator separation और backend authorization को नहीं बदला गया।

## जरूरी deployment step – अभी बाकी
- Supabase Edge Function Secret `ADMIN_ENTRY_CODE` Dashboard → Edge Functions → Secrets में सेट करना होगा।
- `supabase/functions/admin-secret-entry/index.ts` deploy करना होगा।
- इसके बाद ही secret entry वास्तविक server पर काम करेगी। अभी function deploy नहीं की गई है और production database में कोई बदलाव नहीं किया गया है।

## Verification status
- `src/services/backend.js`: `node --check` पास।
- Static checks: Admin bottom-nav entry हटाया गया, logo 5-tap handler मौजूद, Edge Function invoke मौजूद।
- Expo/Android build, device test, Edge Function deployment और live login test अभी नहीं हुए।
- यह v241 source पर आधारित patch है; इसे v240 APK का मूल source न समझें।

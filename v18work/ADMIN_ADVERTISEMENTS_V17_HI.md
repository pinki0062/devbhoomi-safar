# Admin Advertisement Management — V17

## जोड़ा गया
- Admin panel के Advertisement Management menu से विज्ञापन सूची लोड होती है।
- नया विज्ञापन title, advertiser type, image storage path, message, start और end date/time के साथ बनाया जा सकता है।
- नया विज्ञापन हमेशा `active=false` और `approval_status='pending'` के साथ बनता है।
- Admin pending ad को approve/activate, reject या pause कर सकता है।
- विज्ञापन सूची में approval status, active state और campaign dates दिखते हैं।
- Database actions `admin_list_ads`, `admin_create_ad`, `admin_set_ad_status` RPC से चलते हैं; हर RPC active `admin_accounts` membership जाँचता है।

## Supabase में आवश्यक कदम
Supabase SQL Editor में यह migration चलाएँ:
`supabase/migrations/20261130_admin_advertisements.sql`

## मौजूदा सीमाएँ
- Image upload UI अभी नहीं जोड़ा गया; `image_path` में पहले से उपलब्ध private/public storage path देना होगा।
- Customer/Driver/Hotel panels में live ad rendering और date-based delivery अगला चरण है।
- Migration को live database पर चलाकर test नहीं किया गया है।
- यह migration मानती है कि `admin_accounts(user_id, active)` और `ads` table में blueprint के fields तथा UUID `id` मौजूद हैं। अगर वास्तविक schema अलग है तो SQL चलाने से पहले table columns verify करें।
- Approval RPC active admin accounts को अनुमति देती है; Owner/Operator granular permission distinction अभी लागू नहीं है।

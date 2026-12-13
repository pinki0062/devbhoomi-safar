# Devbhoomi Safar v172 — Admin Users List RLS Fix

## मिली हुई समस्या
`src/services/backend.js` का `getAdminProfiles()` `profiles` table से अधिकतम 100 profiles पढ़ता है। लेकिन Supabase `profiles` table पर पहले केवल स्वयं की profile पढ़ने की SELECT policy थी। इस कारण Admin Users List को दूसरे users की profiles RLS के कारण नहीं मिलती थीं।

## किया गया सुधार
Migration `20261202_admin_profiles_read_reports_permission.sql` जोड़ी गई। यह authenticated users के लिए केवल तब profile SELECT की अनुमति देती है जब `private.admin_has_permission('reports')` true हो। यह वही permission है जो Admin UI के Users menu में आवश्यक है। सामान्य उपयोगकर्ता अब भी केवल अपनी profile पढ़ सकते हैं।

## Supabase पर लागू/सत्यापन
- Migration Supabase project `azxlgjqxhncamdykdzjn` पर सफलतापूर्वक लागू हुई।
- `pg_policies` से नई SELECT policy की मौजूदगी सत्यापित हुई।
- यह बदलाव किसी profile data को अपडेट/डिलीट नहीं करता।

## बाकी परीक्षण
Admin Owner और Reports permission वाले Operator account से वास्तविक ऐप में Users List खोलकर जाँचना बाकी है। इस runtime से user session impersonation उपलब्ध नहीं है, इसलिए end-user UI test का दावा नहीं किया जा रहा।

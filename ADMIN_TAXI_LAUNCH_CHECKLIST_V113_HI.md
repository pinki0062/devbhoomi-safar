# Devbhoomi Safar v113 – Admin Taxi Launch Checklist

## क्या बदला
- Admin Service Area / Taxi Setup Readiness स्क्रीन पर Taxi Launch Checklist जोड़ी गई।
- Checklist Active Service Areas के Terrain completion, Hilly/Plain × vehicle-category Fare Coverage (10 slots), Approved Drivers और Approved & Active Vehicles दिखाती है।
- Fare coverage की गणना वास्तविक `getAdminFareRules()` डेटा से होती है; stale readiness summary से अनुमान नहीं लगाया जाता।
- स्क्रीन खोलते समय areas, readiness summary और fare rules साथ में लोड होते हैं। Refresh पर तीनों datasets फिर से लोड होते हैं।
- Fare Coverage refresh अलग से भी उपलब्ध है।
- वास्तविक Driver/Vehicle approval और स्थानीय Terrain confirmation Admin के हाथ में ही रहते हैं; कोई demo data या automatic terrain assignment नहीं जोड़ा गया।

## Supabase
- कोई schema/RPC migration नहीं। मौजूदा `admin_list_service_areas`, `admin_get_taxi_setup_readiness` और `getAdminFareRules` data flow का उपयोग।
- 30 Nov 2026 live DB read: 91 Active Service Areas, 0 Terrain configured, 91 Terrain pending; 0 Active Fare Rules.
- इसलिए 10 fare coverage slots अभी missing हैं। कोई किराया या terrain value अपने-आप नहीं भरी गई।

## Verification
- App.js और backend.js TypeScript transpile diagnostics में syntax errors नहीं होने चाहिए।
- ZIP integrity (`unzip -t`) verify की जाती है।
- यह source/transpile verification है; Expo device runtime या वास्तविक customer booking E2E test नहीं।

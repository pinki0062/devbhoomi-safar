# Devbhoomi Safar v143 — Service ON/OFF Integration & Test Status

## इस अपडेट में
- v142 के Admin Service ON/OFF और Customer Panel visibility integration को बरकरार रखा गया।
- Supabase migration `20261201_enforce_agency_first_service_switches_v2.sql` को migration history के लिए शामिल किया गया।
- Database triggers Local Taxi, Outstation Taxi, Sharing Trip publish और Sharing Seat Booking को service OFF होने पर रोकते हैं।
- Sharing Taxi OFF होने पर customer sharing-trip listing खाली लौटाती है।
- Admin change RPC permission `service_area_management` पर आधारित है और audit log लिखता है।

## Connected Supabase पर
Migration 2026-12-01 को सफलतापूर्वक apply की गई।

## Local static checks
- `node --check App.js`: passed
- `node --check src/services/backend.js`: passed
- ZIP integrity: passed

## अभी बाकी live checks
- Android Expo runtime launch और screen interaction
- वास्तविक Admin login से Service ON/OFF save
- Customer login में ON/OFF visibility refresh
- OFF अवस्था में Taxi/Sharing DB rejection और ON अवस्था में controlled test booking

इन live checks को सफल घोषित नहीं किया गया है। Android/Expo runtime इस environment में उपलब्ध नहीं था।

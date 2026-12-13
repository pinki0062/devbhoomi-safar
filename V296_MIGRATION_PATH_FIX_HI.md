# Devbhoomi Safar v296 — Migration Path Fix

## सुधारा गया
- v295 में Hotel Security Deposit Approval Gate हटाने वाली SQL migration `supabase_migrations/` में थी। Supabase CLI का canonical migration folder `supabase/migrations/` है।
- उसी SQL को canonical folder में timestamped migration के रूप में जोड़ा गया: `20261209030000_remove_hotel_security_deposit_approval_gate.sql`.
- Android `versionCode` को 296 किया गया।

## सुरक्षा जाँच
- Hotel approval के लिए Admin permission आवश्यक है।
- Approved hotel document, approved photo और future room inventory की शर्तें बनी हुई हैं।
- Security Deposit की शर्त हटाई गई है।
- Audit log और owner notification बने हुए हैं।

## अभी लागू नहीं हुआ
- यह migration ZIP में उपलब्ध है; Supabase project पर deploy होने का दावा नहीं है।
- Driver/Hotel Owner/Vehicle Owner का unified subscription अभी लागू नहीं है।
- APK build या Android end-to-end testing नहीं हुई है।

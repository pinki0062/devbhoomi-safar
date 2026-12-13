# Admin Owner / Operator Setup (Hindi)

## क्या जोड़ा गया
- Admin Panel में `Owner / Operator Management` स्क्रीन।
- Owner किसी पहले से OTP-registered user का Supabase Auth User ID डालकर Operator account बना सकता है।
- Operator को चुने हुए permission labels दिए जा सकते हैं।
- Owner Operator account को Active / Inactive कर सकता है।
- इन account-management actions को SQL RPC में Owner-only जाँच से सुरक्षित किया गया है।

## जरूरी prerequisites
1. `public.admin_accounts` table पहले से मौजूद हो और उसमें `user_id`, `admin_level`, `active` columns हों।
2. पहले से एक भरोसेमंद Owner account होना चाहिए (`admin_level = 'Owner'`, `active = true`)। यह migration खुद Owner नहीं बनाती।
3. Operator को जोड़ने से पहले उस व्यक्ति ने ऐप में OTP से account बनाया हो। फिर Supabase Auth Dashboard से उसका User ID लेकर ऐप में भरें।

## Migration
Supabase SQL Editor में यह file चलाएँ:
`supabase/migrations/20261130_admin_owner_operator_permissions.sql`

## सुरक्षा की जरूरी सीमा
यह migration Operator permission labels सेव करती है और Operator account management को Owner-only बनाती है। लेकिन v18 के पुराने Admin action RPCs / direct table policies में अभी हर action पर `permission_set` जाँच लागू नहीं की गई है। इसलिए अभी Operator permissions को पूर्ण server-side access control न मानें और production में Operator login सक्रिय न करें, जब तक अगली security migration में सभी admin actions और RLS policies per-permission enforce न हों।

## Live verification checklist
- Owner login से Operator list खुलتی है।
- Non-Owner से `admin_owner_list_accounts` चलाने पर `Owner permission required` आता है।
- Registered user ID से Operator create होता है।
- Unknown permission label reject होता है।
- Operator deactivate करने के बाद वह active admin checks पास नहीं करता।
- Android app में Owner/Operator screen खुलती है और account list refresh होती है।

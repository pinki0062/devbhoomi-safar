# Devbhoomi Safar – Storage और Admin Operator Audit v151

तारीख: 01 Dec 2026
स्थिति: Live Supabase read-only audit + source-code inspection. इस audit में database policies, buckets या user records में कोई बदलाव नहीं किया गया।

## 1. Storage buckets
सभी 6 buckets private हैं:
- advertisement-images: 5 MB; JPEG/PNG/WebP
- driver-documents: 10 MB; PDF/JPEG/PNG/WebP
- hotel-chat-private: 10 MB; JPEG/PNG/WebP/PDF/TXT/DOC/DOCX
- hotel-documents: size/MIME restriction configured नहीं
- hotel-images: size/MIME restriction configured नहीं
- tour-operator-documents: 10 MB; PDF/JPEG/PNG/WebP

### Verified policies
- Approved hotel photos के लिए customer read केवल approved image row + approved hotel पर निर्भर है।
- Hotel documents private हैं; owner अपने UID folder में upload/read कर सकता है; Admin hotel_verification permission से read कर सकता है।
- Driver documents private हैं; driver अपने UID folder में upload/read कर सकता है; Admin driver_verification permission से read कर सकता है।
- Hotel chat attachments private bucket में हैं; upload के लिए open thread, owner/admin authorization और path UID check है; read thread owner या hotel_support permission वाले Admin तक सीमित है।
- Advertisement और tour operator documents पर भी permission-scoped policies मौजूद हैं।

### सुधार/जोखिम
- hotel-documents और hotel-images buckets पर file size और allowed MIME type सीमा नहीं है। UI/backend validation पर अकेले निर्भर रहना उचित नहीं; bucket-level limits भी तय हों।
- Hotel chat insert policy path में UID को दूसरे folder segment से मिलाती है; read policy thread authorization पर निर्भर है। मौजूदा path structure `${user.id}/${thread}/${timestamp}-${filename}` है, जबकि policy insert path में folder segment 2 को auth.uid() से compare करती है। यह source path और policy का mismatch है: सामान्य upload fail हो सकता है। इसे exact path policy के साथ align करना होगा।
- Chat attachment default MIME `application/octet-stream` है, जबकि bucket allowlist इसे स्वीकार नहीं करती; बिना MIME वाली attachment upload असफल हो सकती है।

## 2. Admin Owner/Operator permissions
`private.admin_has_permission(text)` की जाँच:
- Active Owner को सभी permission checks pass होते हैं।
- Active Operator को केवल तब अनुमति मिलती है जब permission_set JSON array में मांगी गई permission मौजूद हो।
- Live data में 1 active Owner और 1 active Operator मिला। Operator का permission_set खाली array है; इसलिए अभी कोई scoped permission नहीं मिलती।
- Admin accounts और user_roles की RLS policies user को केवल अपना account/role पढ़ने देती हैं।

## 3. Chat timestamp issue
Source `src/services/backend.js` में `sendHotelSupportMessage()` message insert के बाद `hotel_support_threads.updated_at` को client-side update करता है, लेकिन उस update का error check नहीं करता। Live RLS में thread UPDATE केवल `hotel_support` permission वाले Admin को है; owner के लिए UPDATE policy नहीं है। इसलिए owner का message insert सफल हो सकता है जबकि thread timestamp stale रहे।

सुरक्षित प्रस्ताव: database trigger द्वारा message insert पर parent thread का updated_at बदलना, या owner/admin scope वाला narrowly authorized RPC. अभी कोई live SQL/DDL लागू नहीं किया गया।

## 4. अगला काम
1. Chat attachment path policy को source path से align करना।
2. Hotel document/image bucket-level MIME और size limits तय करना।
3. Chat timestamp के लिए least-privilege trigger/RPC बनाकर migration और read-only verification करना।
4. Operator permissions UI और backend permission key names का end-to-end मिलान; operator को कोई permission बिना Owner के निर्देश के न देना।
5. कोई real user upload या test booking नहीं बनाई गई। Payment integration अभी भी सबसे अंत में रहेगी।

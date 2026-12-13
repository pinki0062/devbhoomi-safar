# Devbhoomi Safar – Hotel Chat और Storage Fix v152

तारीख: 01 दिसंबर 2026

## लागू किए गए सुधार
- Chat attachment path अब `thread_id/user_id/filename` है; Storage INSERT policy के folder checks से मेल खाता है।
- Attachment MIME type allowlist लागू: JPEG, PNG, WEBP, PDF, TXT, DOC, DOCX. अज्ञात MIME को `application/octet-stream` मानकर upload करने के बजाय स्पष्ट error आता है।
- Chat attachments पर 10 MB client check; image uploads पर भी 10 MB client check।
- `hotel_support_messages` INSERT के बाद database trigger `hotel_support_threads.updated_at` अपडेट करता है। Client-side thread UPDATE हटाया गया। Trigger SECURITY DEFINER है, fixed `search_path` के साथ; direct EXECUTE PUBLIC/anon/authenticated से revoke है।
- `hotel-images`, `hotel-documents`, `hotel-chat-private` buckets private रखे; तीनों पर 10 MB सीमा और MIME allowlist लागू।
- Storage INSERT policy chat path में `folder 1=thread id`, `folder 2=auth.uid()` और open thread + owner/admin permission जाँचती है।

## Live verification
- Trigger `hotel_support_message_touch_thread` मौजूद और `AFTER INSERT` verified।
- Trigger function `SECURITY DEFINER`, `search_path=public, pg_temp`; anon और authenticated के लिए direct EXECUTE false।
- तीनों buckets private और 10 MB/MIME restrictions verified।
- Chat Storage INSERT policy का path check verified।
- `src/services/backend.js` पर `node --check` सफल।

## सीमा
किसी वास्तविक owner account से file upload/chat message भेजकर E2E test नहीं किया गया; user ने testing अभी न करने को कहा है। इसलिए source + live schema verification हुई है, device runtime test नहीं।

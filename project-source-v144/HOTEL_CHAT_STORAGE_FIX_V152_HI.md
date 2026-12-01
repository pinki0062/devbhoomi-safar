# Devbhoomi Safar – Hotel Chat और Storage Fix v152

01 दिसंबर 2026

- Chat attachment path `thread_id/user_id/filename` किया; Storage policy के folder checks से मेल।
- Attachment MIME allowlist: JPEG, PNG, WEBP, PDF, TXT, DOC, DOCX. Unknown MIME पर error, octet-stream fallback नहीं।
- Chat attachment और hotel image client-side size check 10 MB।
- Message INSERT पर database trigger thread.updated_at अपडेट करता है; client-side owner UPDATE हटाया। Trigger SECURITY DEFINER, fixed search_path, direct EXECUTE PUBLIC/anon/authenticated से revoke।
- hotel-images, hotel-documents, hotel-chat-private private + 10 MB और MIME allowlist।
- Live verification: trigger, policy, buckets verified; backend.js `node --check` passed; ZIP integrity passed.
- E2E owner/device upload/chat test नहीं किया गया, क्योंकि अभी testing रोकने का निर्देश है.
# Devbhoomi Safar – Storage और Admin Operator Audit v151

तारीख: 01 Dec 2026. Live Supabase read-only audit + source inspection. कोई database change नहीं।

## Storage
सभी 6 buckets private हैं: advertisement-images (5 MB, JPEG/PNG/WebP), driver-documents (10 MB, PDF/JPEG/PNG/WebP), hotel-chat-private (10 MB, JPEG/PNG/WebP/PDF/TXT/DOC/DOCX), hotel-documents (no bucket-level size/MIME restriction), hotel-images (no bucket-level size/MIME restriction), tour-operator-documents (10 MB, PDF/JPEG/PNG/WebP).

Approved hotel photos customer-readable only when image and hotel are approved. Driver and hotel documents are private and owner/admin scoped. Hotel chat bucket is private.

Finding: source upload path is `${user.id}/${thread}/${timestamp}-${filename}` but hotel_chat_storage_insert checks foldername(name)[2] = auth.uid(). These positions do not match, so normal attachment upload can fail. Also source defaults missing MIME to application/octet-stream, which is not in bucket allowlist. Hotel document/image bucket-level MIME and size limits are absent.

## Admin Operator
private.admin_has_permission grants all checks to active Owner; active Operator passes only if permission_set JSON array contains requested key. Live data: one active Owner and one active Operator; Operator permission_set is empty, so it currently has no scoped permissions. admin_accounts and user_roles RLS expose only own row.

## Chat timestamp
sendHotelSupportMessage inserts message then tries client-side update of hotel_support_threads.updated_at without checking update error. RLS allows thread UPDATE only to hotel_support admins; owners have no UPDATE policy. Owner message can save while thread timestamp stays stale. Recommended least-privilege message-insert trigger or scoped RPC. No live DDL applied.

Next: align attachment path policy, set bucket limits, implement and verify timestamp trigger/RPC, reconcile Operator permission UI/backend keys. No test user uploads/bookings; payment remains last.
# Devbhoomi Safar v37 — Driver Documents, History & Earnings

## इस चरण में
- Driver अपने License, Vehicle RC, Identity या Other document को PDF/JPG/PNG/WEBP में private `driver-documents` bucket पर भेज सकता है (अधिकतम 10 MB)।
- Upload के बाद `driver_documents.review_status='pending'` रहता है। Driver केवल अपने दस्तावेज़ देख सकता है।
- Admin के Driver Document Review menu में pending दस्तावेज़ खुलते हैं; signed URL 5 मिनट के लिए और Admin permission check के बाद बनता है। Admin approve/reject करता है; निर्णय audit log में दर्ज होता है।
- Driver के लिए Taxi ride history और completed Taxi gross fare summary जोड़ी गई। यह payout/settlement ledger नहीं है और Sharing Taxi income इसमें शामिल नहीं है।

## Live Supabase
- Private bucket `driver-documents`, 10 MB limit और PDF/JPEG/PNG/WEBP MIME allowlist बनाया/अपडेट किया।
- Storage insert/read policies owner folder और Admin `driver_verification` permission तक सीमित।
- `admin_list_pending_driver_documents()` और `admin_review_driver_document(uuid,text)` authenticated-only RPC जोड़े।

## सीमाएँ
- Driver document upload/approval का वास्तविक Android test बाकी है।
- Driver profile approval अभी भी Admin approval से अलग है; document approval अपने आप driver को approved नहीं करता।
- Earnings केवल completed Taxi bookings के fare fields जोड़ता है; commission, cash collection, refunds और bank payout ledger अभी नहीं हैं।
- Sharing Taxi earning allocation अभी शामिल नहीं है।

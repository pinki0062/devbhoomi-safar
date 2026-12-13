# Devbhoomi Safar v68 — Owner Audit Logs

## इस अपडेट में
- Admin Dashboard में Owner-only Audit Logs खोलने का कार्ड जोड़ा गया।
- Owner नवीनतम 200 गतिविधियाँ देख सकता है; backend अधिकतम 500 rows की सीमा लगाता है।
- रिकॉर्ड में Actor, Action, Target, समय और Metadata दिखाई देते हैं।
- Operator और anonymous users को यह रिपोर्ट backend RPC से भी नहीं मिलेगी।
- Backend method `getOwnerAuditLogs()` जोड़ा गया।

## Supabase
Migration: `20261130_owner_audit_log_viewer_v68.sql`
RPC: `public.owner_list_audit_logs(p_limit integer default 200)`

## ध्यान दें
Audit Logs table में इस जाँच के समय कोई रिकॉर्ड नहीं था। इसलिए स्क्रीन खाली दिख सकती है जब तक मौजूदा/आगे के audited actions रिकॉर्ड न बनाएं। यह बदलाव पहले से न बने पुराने events को वापस नहीं बना सकता।

## सीमाएँ
- UI में नवीनतम 200 रिकॉर्ड दिखते हैं (backend cap 500)।
- यह बदलाव केवल existing `audit_logs` entries पढ़ता है; हर Admin action के लिए audit event मौजूद होना अभी अलग-अलग RPCs/triggers पर निर्भर है।
- Android/mobile testing अभी अंतिम चरण में बाकी है।


## v69 अपडेट

Tour Package Admin changes के audit trigger और लागू करने के निर्देश के लिए `README_V69_HI.md` तथा `ADMIN_AUDIT_LOGGING_V69_HI.md` देखें।

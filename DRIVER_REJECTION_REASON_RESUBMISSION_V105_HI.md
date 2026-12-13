# Devbhoomi Safar — Driver Review Reasons & Resubmission v105

## उद्देश्य
Admin जब Driver Profile, License/RC/Identity document या Vehicle reject करे तो स्पष्ट कारण दर्ज हो। Driver अपने निजी panel में कारण पढ़कर सही जानकारी/दस्तावेज़ दोबारा जमा कर सके।

## Supabase बदलाव
- `driver_profiles.review_note`, `driver_documents.review_note`, `vehicles.review_note` columns जोड़े गए; प्रत्येक अधिकतम 500 characters.
- Admin rejection RPCs अब reason अनिवार्य करते हैं:
  - `admin_set_driver_status(uuid,text,text)`
  - `admin_review_driver_document(uuid,text,text)`
  - `admin_review_driver_vehicle(uuid,text,text)`
- Approval पर पुराने rejection notes साफ होते हैं। Rejection note audit log metadata में भी दर्ज होता है।
- Vehicle reject होने पर यदि Driver के पास कोई दूसरा Approved Active Vehicle नहीं है, Driver को Offline किया जाता है।
- `admin_get_driver_approval_checklist(uuid)` अब profile, latest required document और rejected vehicle reasons देता है।
- RPCs SECURITY DEFINER + fixed search_path; PUBLIC/anon execute revoked; authenticated execute granted; function body में `driver_verification` permission check है।

## Expo UI
- Admin approvals list में Driver rejection reason field.
- Admin driver document review में rejection reason mandatory.
- Admin vehicle review में rejection reason mandatory.
- Driver panel में Profile, document और vehicle rejection reason दिखाई देते हैं.
- Driver नई document copy upload कर सकता है; latest document status approval checklist में निर्णायक रहता है.
- Hotel approval flow unchanged.

## Safety
- कोई test Driver/Vehicle या नकली document नहीं बनाया गया.
- Driver approval अभी भी latest License, RC, Identity Approved और कम-से-कम एक Approved Vehicle पर निर्भर है.
- Re-uploaded required document approved Driver को Pending + Offline करता है; नई review/approval जरूरी रहती है.

## Validation
- App.js TypeScript transpile diagnostics: 0 errors.
- src/services/backend.js TypeScript transpile diagnostics: 0 errors.
- Live migration applied and RPC security checked.
- Real user end-to-end review test अभी संभव नहीं क्योंकि project में driver profiles शून्य हैं.

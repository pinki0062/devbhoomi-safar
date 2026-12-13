# Devbhoomi Safar v141 — Tour Operator App + Admin Workflow

## इस संस्करण में
- Customer/partner home screen में Tour Operator Panel जोड़ा गया।
- Tour Operator Registration: business name, legal name, business type, address, district, PIN, contact, website और Uttarakhand Tourism certificate reference.
- Registration profile `tour_operator_profiles` में signed-in user के अंतर्गत सेव होता है।
- Tour Operator documents: PAN, proprietorship/business proof, address proof, tourism certificate, GST (if applicable), bank proof, affidavit, identity proof, other.
- Documents `tour-operator-documents` private bucket में upload होते हैं; 10 MB limit और PDF/JPG/PNG/WEBP allowlist.
- Applicant अपने आवेदन और document review status देख सकता है।
- Admin menu में dedicated `tour_operator_verification` permission और Tour Operator Verification queue.
- Admin application approve/reject/suspend कर सकता है; document approve/reject कर सकता है; signed preview URL 15 minutes का.
- Existing hotel, tour package, taxi, driver, and admin features preserved from v140.

## Database dependencies
यह app पहले से लागू migrations पर निर्भर है:
1. `tour_operator_registration_and_document_verification_v1`
2. `tour_operator_verification_dedicated_admin_permission_v2`

इन migrations को दोबारा चलाने की जरूरत नहीं है।

## Testing status
- `node --check App.js` passed.
- `node --check src/services/backend.js` passed.
- Supabase RPC signatures and table columns verified against connected project.
- Live mobile OTP, upload, signed URL, and Admin approval flow अभी वास्तविक logged-in device sessions से end-to-end test नहीं हुआ है।
- Tourism Department registration/eligibility remains a separate legal process; App approval is not a government registration certificate.

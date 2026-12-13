# Devbhoomi Safar v49 — Driver Vehicle Approval Workflow

## इस संस्करण में
- `vehicles.verification_status` जोड़ा गया: pending / approved / rejected.
- पहले से active वाहन records को approved status में migrate किया गया; inactive वाहन pending रहेंगे.
- Admin के लिए Pending Driver Vehicle Review menu और सूची जोड़ी गई.
- Admin vehicle approve/reject कर सकता है; निर्णय audit_logs में दर्ज होता है.
- नया वाहन default रूप से inactive और pending रहेगा.
- Driver approval अब किसी नए pending vehicle को अपने-आप active/approved नहीं करता. Taxi acceptance और online status के लिए approved active vehicle जरूरी रहता है.

## Supabase migrations
- `driver_vehicle_admin_verification_v49`
- `preserve_vehicle_level_approval_when_driver_status_changes`

## परीक्षण
- App.js और src/services/backend.js पर `node --check` पास.
- ZIP integrity test पास.
- Android runtime test अभी जानबूझकर बाद के चरण के लिए छोड़ा गया है.

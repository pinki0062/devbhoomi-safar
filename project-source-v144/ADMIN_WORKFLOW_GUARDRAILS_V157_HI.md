# Devbhoomi Safar – Admin Workflow Guardrails v157

तारीख: 01 दिसंबर 2026

## लागू किए गए सुधार
1. Tour Operator Approval: PAN, Proprietorship/Business Proof, Business Address Proof और Identity Proof Admin-approved होने जरूरी। Tourism Certificate number दिया हो तो certificate document approved, expiry मौजूद और valid, issue date future में नहीं और expiry issue date के बाद हो। UI और server RPC दोनों पर guard.
2. Parcel transitions: Pending → Quoted/Cancelled; Quoted → Accepted/Cancelled; Accepted → Picked Up/Cancelled; Picked Up → In Transit; In Transit → Delivered. अन्य transitions blocked। Quoted के लिए positive quote और Accepted के लिए quote जरूरी।
3. Complaints: नए complaint का default pending; पुराने open rows pending में normalize; Admin RPC canonical statuses enforce करती है।

## Verification
- Live RPC definitions में तीनों guards verified.
- तीनों RPC anon EXECUTE=false, authenticated EXECUTE=true; internal permission checks कायम.
- complaints default pending verified; वर्तमान rows open=0, pending=0.
- App.js, backend.js, index.js TypeScript transpile diagnostics 0.
- ZIP integrity check passed.
- कोई test user/booking/complaint/operator record नहीं बनाया; कोई device E2E test नहीं किया।
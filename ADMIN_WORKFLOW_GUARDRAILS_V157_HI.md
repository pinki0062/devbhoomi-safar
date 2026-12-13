# Devbhoomi Safar – Admin Workflow Guardrails v157

तारीख: 01 दिसंबर 2026

## लागू किए गए सुधार

1. **Tour Operator Approval (server-side):** Approve करने से पहले PAN, Proprietorship/Business Proof, Business Address Proof और Identity Proof के दस्तावेज़ Admin द्वारा approved होना अनिवार्य। यदि Tourism Certificate number दिया गया है तो उसका document approved होना, expiry date मौजूद और expired न होना, issue date भविष्य की न होना तथा expiry issue date के बाद होना आवश्यक। UI में भी approval click पर वही document checklist fetch करके पहले जाँच होती है। Server-side RPC अंतिम सुरक्षा जाँच है।
2. **Parcel state machine:** Pending → Quoted/Cancelled; Quoted → Accepted/Cancelled; Accepted → Picked Up/Cancelled; Picked Up → In Transit; In Transit → Delivered. अन्य jumps blocked। Quoted status के लिए positive quote अनिवार्य; Accepted के लिए existing/new quote आवश्यक।
3. **Complaints:** नए complaint का default `pending`; पुराने `open` status को `pending` में normalize किया; Admin status RPC अनुमत statuses को enforce करती है।

## Verification
- Live Supabase functions में Tour Operator document guard, Parcel transition guard और positive quote guard मौजूद verify किया।
- तीनों RPCs anon EXECUTE=false और authenticated EXECUTE=true; प्रत्येक function में permission check कायम।
- Complaints status default `'pending'::text` verified; वर्तमान live rows में `open=0`, `pending=0`.
- कोई test user, parcel, complaint या tour operator record नहीं बनाया। Device E2E test नहीं किया।
- App.js JSX/TypeScript transpile diagnostic check किया; ZIP integrity check किया।

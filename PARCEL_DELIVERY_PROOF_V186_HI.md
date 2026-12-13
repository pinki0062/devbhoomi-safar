# Devbhoomi Safar v186 — Parcel Delivery Proof

## इस Checkpoint में
- Admin Parcel Booking List में `in_transit` Booking के लिए Gallery से Delivery Proof फोटो चुनने का विकल्प।
- JPG/JPEG, PNG और WEBP; अधिकतम 5 MB।
- फोटो `parcel-private` Private Storage में Admin के अपने UID folder में Upload होती है।
- Delivery को `delivered` करने के लिए अब Proof Path अनिवार्य है।
- नया `admin_mark_parcel_delivered(uuid,text)` RPC केवल `booking_management` अनुमति वाले Admin को उपलब्ध है।
- RPC Booking row lock करता है, केवल `in_transit` से `delivered` transition स्वीकार करता है, Storage object की मौजूदगी जाँचता है, `delivered_at` और `delivery_proof_path` सेव करता है और Audit Log लिखता है।
- RPC fail होने पर App uploaded photo को हटाने की कोशिश करता है।

## जाँच
- Supabase migration लागू: सफल।
- Live schema check: RPC मौजूद, दोनों delivery columns मौजूद, Admin upload policy मौजूद।
- `src/services/backend.js`: `node --check` सफल।
- `App.js` JSX transpile diagnostics: 0।
- Device Gallery Upload और वास्तविक parcel journey अभी फोन पर E2E test नहीं हुए।

## सीमा
यह Admin-verified delivery proof flow है। अलग courier/parcel-agent role और driver-side delivery workflow अभी मौजूद/सत्यापित नहीं है। Parcel service को Admin द्वारा वास्तविक संचालन और pricing तैयार होने तक बंद ही रखना चाहिए।

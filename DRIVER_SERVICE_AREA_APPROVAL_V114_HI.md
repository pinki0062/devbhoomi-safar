# Devbhoomi Safar v114 — Driver Service Area & Approval (Hindi)

## बदलाव
- Driver Service Area चयन अब उत्तराखंड के सभी 13 जिलों के अनुसार grouped है: अल्मोड़ा, बागेश्वर, चमोली, चंपावत, देहरादून, हरिद्वार, नैनीताल, पौड़ी गढ़वाल, पिथौरागढ़, रुद्रप्रयाग, टिहरी गढ़वाल, ऊधम सिंह नगर और उत्तरकाशी।
- Driver district/locality search कर सकता है; UI केवल Supabase से आए Active service areas दिखाता है। किसी locality को स्वयं से नहीं बनाया गया।
- Admin approval screen में भी 13 district-wise grouping के साथ driver-specific service areas assign होते हैं। Save के बाद checklist refresh होती है।
- Supabase `admin_set_driver_status` approval gate में effective service area count अनिवार्य किया गया: Admin-assigned areas मौजूद हों तो वही effective set है, अन्यथा driver-selected areas। शून्य effective area होने पर approval reject होता है।
- Driver selection save करने और Admin assignment के बाद driver offline रहता है; existing server-side scope restrictions और audit logs बने रहते हैं।

## Supabase
Updated existing `public.admin_set_driver_status(uuid,text,text)` function in place. No table/schema migration required. It continues to require latest approved license, RC, identity, and at least one approved vehicle, and now additionally requires at least one effective service area. Audit metadata records the service-area requirement and effective count.

## Verification
- Confirm function definition and authenticated execute privilege.
- Confirm current service-area data and 13 district names from project data; no terrain assumptions or new localities added.
- TypeScript transpile diagnostics and ZIP integrity checked.
- No live device/E2E driver approval test claimed because no real driver test account/data is available.

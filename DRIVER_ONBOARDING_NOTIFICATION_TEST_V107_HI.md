# Devbhoomi Safar — Driver Onboarding & Notification Test Plan (v107)

## उद्देश्य
Driver OTP onboarding, document/vehicle verification, rejection reason, re-submission और in-app notification को वास्तविक Driver account से सुरक्षित तरीके से जाँचना। यह checklist है; कोई नकली Driver, document, vehicle या notification database में नहीं बनाया गया है।

## Live backend preflight (30 Nov 2026)
- Supabase project ACTIVE_HEALTHY.
- `notifications` columns: `id`, `user_id`, `title`, `body`, `read_at`, `created_at`.
- RLS: authenticated user केवल अपने notifications SELECT/UPDATE कर सकता है (`user_id = auth.uid()`).
- `notifications` table `supabase_realtime` publication में शामिल है.
- Driver profile/document/vehicle review के तीनों Admin RPC notification insert करते हैं:
  - `admin_set_driver_status`
  - `admin_review_driver_document`
  - `admin_review_driver_vehicle`
- Driver review RPCs authenticated role के लिए callable हैं; अंदर `private.admin_has_permission('driver_verification')` जाँच है.
- Live Driver profiles अभी 0 हैं; इसलिए वास्तविक end-to-end result अभी pending है.

## वास्तविक परीक्षण क्रम
1. Expo Android app में नए Driver के मोबाइल नंबर से OTP login करें; सही OTP से account खोलें.
2. Driver profile और vehicle details भरें; License, RC और Identity documents upload करें.
3. Admin Panel में Driver Approval, Document Review और Vehicle Review खोलें.
4. पहले एक document Reject करें और स्पष्ट कारण लिखें. Driver account में वापस जाकर Notifications खोलें: document type, rejection reason और corrected copy upload करने का निर्देश दिखना चाहिए.
5. Driver से corrected document नई upload entry के रूप में भेजें. Admin नई pending entry approve करे. Driver को approval notification मिलना चाहिए.
6. Vehicle Reject करके कारण दें; Driver को vehicle rejection notification मिले. यदि कोई दूसरा approved active vehicle नहीं है तो Driver Offline रहना चाहिए.
7. सभी required latest documents (License, RC, Identity) और कम-से-कम एक approved vehicle उपलब्ध होने पर Admin Driver को Approve करे. Driver को approval notification मिले.
8. Notifications में Refresh, Mark as read, unread count और live realtime arrival जाँचें.
9. दूसरे signed-in user से जाँचें कि पहले Driver की notifications पढ़ी/बदली नहीं जा सकतीं.

## Expected security behavior
- Driver सीधे किसी अन्य user की notification नहीं पढ़ सकता/बदल सकता.
- Driver client से Admin review RPC permission bypass नहीं कर सकता.
- Rejection reason blank हो तो Reject action fail होना चाहिए.
- Driver approval latest required documents और approved vehicle के बिना fail होना चाहिए.
- Private document storage path notification में नहीं जाना चाहिए.

## Test evidence to record
- Driver account ID (internal test record में; public chat में साझा न करें).
- प्रत्येक upload का status और Admin decision.
- Notification title/body और received timestamp.
- Unread count before/after Mark as read.
- Cross-user RLS negative test result.

## अभी की सीमा
बिना वास्तविक Driver OTP session और uploads के test pass घोषित नहीं किया जा सकता. किसी वास्तविक test के समय user की सहमति से एक नियंत्रित Driver account का उपयोग करें. Production users के records को test data की तरह न बदलें.

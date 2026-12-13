# Devbhoomi Safar — Hotel Module Audit & Hardening v234

तारीख: 06 दिसंबर 2026  
आधार: `Devbhoomi-Safar-v233-Parcel-Form-Upgrade-Source.zip` और linked Supabase project का read-only audit.

## इस चरण में किए गए सुधार

1. Hotel Owner Registration में नाम, पूरा पता, category, owner name और 10-digit owner mobile की स्पष्ट client-side validation.
2. Hotel registration map coordinates में latitude/longitude pair और valid numeric ranges की validation.
3. Hotel booking में strict calendar date validation, past check-in रोकना और check-out > check-in सुनिश्चित करना.
4. एक booking में duplicate room IDs रोकना और कुल selected rooms को 10 तक सीमित करना.
5. Existing server-side `create_hotel_booking` RPC को यथावत रखा गया; वही approved hotel, active room, date-wise inventory lock, room availability, price, guest allocation और atomic inventory deduction जाँचता है.
6. Hotel Owner Menu, room activation, availability management, photo/document review, booking management और support chat के मौजूदा flows सुरक्षित रखे गए.

## Live Supabase audit में सत्यापित

- `create_hotel_booking(p_hotel_id, p_check_in, p_check_out, p_guests, p_payment_method, p_items)` deployed है.
- `cancel_hotel_booking(p_group_id)` deployed है और unpaid pending booking cancellation पर inventory वापस जोड़ता है.
- `hotel_owner_confirm_booking`, `hotel_owner_reject_booking` और `owner_update_room_inventory` deployed हैं.
- इन RPCs पर authenticated execute उपलब्ध और anon execute बंद है.
- Hotel, room, inventory, booking, image और document tables पर RLS enabled है.
- Customer booking read, owner booking read, Admin verification/media review policies मौजूद हैं.

## सुरक्षा सुधार — लागू और verify

`hotels` table पर duplicate permissive policy `Devboomi owners update own hotel details` की `WITH CHECK` केवल owner_id देखती थी। PostgreSQL में permissive UPDATE policies OR होती हैं; इसलिए यह stricter `Owners can update own hotel details` policy की pending-only approval restriction को bypass कर सकती थी।

इसे live Supabase से drop किया गया और source migration `20261206090915_hotel_owner_rls_policy_hardening.sql` में भी दर्ज किया गया। Re-query में अब केवल ये UPDATE policies बचीं:
- Admin hotel verification permission policy.
- Owner policy जिसमें `owner_id = auth.uid()` और updated row पर `approval_status = 'pending'` दोनों अनिवार्य हैं.

## अभी बाकी — APK से पहले आवश्यक वास्तविक परीक्षण

1. Hotel Owner OTP login और actual new hotel registration.
2. Registration के बाद hotel pending state; Admin approve/reject और rejection reason.
3. Room add → inactive by default → owner activate → customer listing.
4. Hotel image/document upload, private storage access और Admin review.
5. Customer booking, mixed room types, date-wise inventory, concurrent booking/overbooking test.
6. Owner confirm/reject और customer cancellation; inventory restoration.
7. Android पर owner/customer/admin end-to-end UI test.
8. Payment gateway/refund provider अभी integrated नहीं; UI cancellation को refund complete नहीं मानना.

## Live data स्थिति

Live schema/policies/functions audit सफल रहा। Booking table में अभी 0 booking records हैं; इसलिए वास्तविक booking/cancellation runtime scenario चलाकर प्रमाणित नहीं किया गया। किसी test hotel/customer/owner का fake data insert नहीं किया गया।

## निष्कर्ष

Source-level validation और एक वास्तविक RLS security defect का fix लागू है। Hotel Module को अभी production-complete या APK-release-ready घोषित नहीं किया जा सकता; ऊपर दिए गए device/end-to-end tests बाकी हैं।

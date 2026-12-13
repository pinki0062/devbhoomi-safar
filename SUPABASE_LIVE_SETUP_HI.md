# Devbhoomi Safar — Supabase Live Setup (Hindi)

## Live connection ki sthiti
- `src/services/supabase.js` mein Supabase Project URL aur `sb_publishable_...` publishable key configured hain.
- Publishable/anon key mobile app mein use ki ja sakti hai; isse database ki security RLS policies se aati hai.
- **Service role / secret key is project mein kabhi add na karein.** Use ZIP, Expo app, Git, screenshots ya chat mein share na karein.
- Is ZIP ko banate waqt remote Supabase project se authenticated connection ya live SQL execution nahi kiya gaya. Isliye ise “live database verified” na samjhein.

## Migrations jo is project mein maujood hain
`supabase/migrations/` mein ye files hain:
1. `20261129_add_booking_vehicle_category.sql`
2. `20261129_public_approved_hotel_photos.sql`
3. `20261130_admin_hotel_media_review.sql`
4. `20261130_hotel_support_chat.sql`
5. `20261130_admin_advertisements.sql`

### Apply karne se pehle
1. Supabase Dashboard → SQL Editor mein sahi Devbhoomi project select karein.
2. Database ka backup lein.
3. Har migration ko ek-ek karke kholen aur pehle uske assumptions (tables, columns, buckets, roles) verify karein.
4. Base schema mein referenced tables maujood hon tabhi migration run karein. Ye files base schema ka replacement nahi hain.
5. Har migration ke baad success/error aur affected objects check karein.
6. Storage buckets `hotel-images`, `hotel-documents`, `hotel-support-chat` aur unki policies verify karein; code mein bucket names ka use hai, lekin migration file akeli har bucket create karne ki guarantee nahi deti.
7. RLS enabled ho aur policies owner/admin ke scope ko sahi enforce karein. Public listing mein sirf approved hotel/photos dikhne chahiye.

## Important unresolved backend dependencies
- `create_hotel_booking(...)` ka exact signature aur `p_items` JSON contract database se match karna hai.
- App `cancel_hotel_booking(p_group_id)` RPC call karta hai; v17 migrations mein is function ki definition nahi mili.
- `owner_update_room_inventory` RPC ka exact signature aur booked inventory guard live DB par verify karna hai.
- Chat aur ads RPC/table assumptions ko live schema se verify karna hai.
- Admin photo/document review RPCs ko live schema aur `admin_accounts` permissions se verify karna hai.

## Expo run checklist
1. ZIP extract karein.
2. Project root mein `npm install` chalayein.
3. Expo project mein `npx expo start -c` chalayein.
4. Android par login, customer hotel listing, owner upload, admin review, chat, booking aur cancellation ko test accounts se check karein.
5. Errors ko fix karne se pehle SQL/RLS/storage errors ka exact message save karein.

## Secrets policy
- `sb_publishable_...` public client key hai, phir bhi production security RLS par depend karti hai.
- `service_role`, secret API keys, payment gateway secret, SMS provider credentials ko mobile bundle/ZIP mein na rakhein.
- Secrets sirf Supabase Edge Function secrets ya secure server environment mein rakhein.

**Status:** Supabase client configuration present; remote database migrations, RLS, Storage, RPC and Android end-to-end tests pending. Payment gateway intentionally deferred until all modules are developed, as requested.

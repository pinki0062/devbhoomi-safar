-- Devbhoomi Safar: Admin RLS permission scoping
-- Applied to live Supabase on 2026-11-30.
-- This migration narrows Operator access; Owner bypass is built into private.admin_has_permission().

DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.booking_events;
CREATE POLICY "Devboomi admins with booking permission view booking events" ON public.booking_events FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.bookings;
CREATE POLICY "Devboomi admins with booking permission view bookings" ON public.bookings FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.complaints;
CREATE POLICY "Devboomi admins with complaints permission view complaints" ON public.complaints FOR SELECT TO authenticated USING (private.admin_has_permission('complaints'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.driver_documents;
CREATE POLICY "Devboomi admins with driver verification permission view driver documents" ON public.driver_documents FOR SELECT TO authenticated USING (private.admin_has_permission('driver_verification'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.driver_profiles;
CREATE POLICY "Devboomi admins with driver verification permission view driver profiles" ON public.driver_profiles FOR SELECT TO authenticated USING (private.admin_has_permission('driver_verification'));
DROP POLICY IF EXISTS "Devboomi admins view hotel booking groups" ON public.hotel_booking_groups;
CREATE POLICY "Devboomi admins with booking permission view hotel booking groups" ON public.hotel_booking_groups FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi admins view hotel booking items" ON public.hotel_booking_items;
CREATE POLICY "Devboomi admins with booking permission view hotel booking items" ON public.hotel_booking_items FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.hotel_bookings;
CREATE POLICY "Devboomi admins with booking permission view hotel bookings" ON public.hotel_bookings FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi admins update hotel documents" ON public.hotel_documents;
DROP POLICY IF EXISTS "Devboomi admins view hotel documents" ON public.hotel_documents;
DROP POLICY IF EXISTS "Admins can update hotel documents" ON public.hotel_documents;
DROP POLICY IF EXISTS "Admins can view all hotel documents" ON public.hotel_documents;
CREATE POLICY "Devboomi admins with hotel verification update hotel documents" ON public.hotel_documents FOR UPDATE TO authenticated USING (private.admin_has_permission('hotel_verification')) WITH CHECK (private.admin_has_permission('hotel_verification'));
CREATE POLICY "Devboomi admins with hotel verification view hotel documents" ON public.hotel_documents FOR SELECT TO authenticated USING (private.admin_has_permission('hotel_verification'));
DROP POLICY IF EXISTS "Devboomi admins update hotel images" ON public.hotel_images;
DROP POLICY IF EXISTS "Devboomi admins view hotel images" ON public.hotel_images;
DROP POLICY IF EXISTS "Admins can update hotel images" ON public.hotel_images;
DROP POLICY IF EXISTS "Admins can view all hotel images" ON public.hotel_images;
CREATE POLICY "Devboomi admins with media review update hotel images" ON public.hotel_images FOR UPDATE TO authenticated USING (private.admin_has_permission('hotel_media_review')) WITH CHECK (private.admin_has_permission('hotel_media_review'));
CREATE POLICY "Devboomi admins with media review view hotel images" ON public.hotel_images FOR SELECT TO authenticated USING (private.admin_has_permission('hotel_media_review'));
DROP POLICY IF EXISTS "Devboomi admins view all hotel rooms" ON public.hotel_rooms;
CREATE POLICY "Devboomi admins with hotel verification view hotel rooms" ON public.hotel_rooms FOR SELECT TO authenticated USING (private.admin_has_permission('hotel_verification'));
DROP POLICY IF EXISTS "Devboomi admins approve hotels" ON public.hotels;
CREATE POLICY "Devboomi admins with hotel verification update hotels" ON public.hotels FOR UPDATE TO authenticated USING (private.admin_has_permission('hotel_verification')) WITH CHECK (private.admin_has_permission('hotel_verification'));
DROP POLICY IF EXISTS "Devboomi admins view all hotels" ON public.hotels;
CREATE POLICY "Devboomi admins with hotel verification view hotels" ON public.hotels FOR SELECT TO authenticated USING (private.admin_has_permission('hotel_verification'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.parcel_bookings;
CREATE POLICY "Devboomi admins with booking permission view parcel bookings" ON public.parcel_bookings FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.reviews;
CREATE POLICY "Devboomi admins with reports permission view reviews" ON public.reviews FOR SELECT TO authenticated USING (private.admin_has_permission('reports'));
DROP POLICY IF EXISTS "Devboomi admins view all room inventory" ON public.room_inventory;
CREATE POLICY "Devboomi admins with hotel verification view room inventory" ON public.room_inventory FOR SELECT TO authenticated USING (private.admin_has_permission('hotel_verification'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.shared_taxi_bookings;
CREATE POLICY "Devboomi admins with booking permission view shared taxi bookings" ON public.shared_taxi_bookings FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.shared_taxi_trips;
CREATE POLICY "Devboomi admins with booking permission view shared taxi trips" ON public.shared_taxi_trips FOR SELECT TO authenticated USING (private.admin_has_permission('booking_management'));
DROP POLICY IF EXISTS "Devboomi active admins view all" ON public.vehicles;
CREATE POLICY "Devboomi admins with driver verification permission view vehicles" ON public.vehicles FOR SELECT TO authenticated USING (private.admin_has_permission('driver_verification'));

-- Remove legacy user_roles.Admin bypasses from Storage.
DROP POLICY IF EXISTS "Admins can view all hotel images 1f678hd_0" ON storage.objects;
CREATE POLICY "Scoped admins view hotel image files" ON storage.objects FOR SELECT TO authenticated USING (bucket_id='hotel-images' AND EXISTS (SELECT 1 FROM public.hotel_images hi WHERE hi.storage_path=objects.name AND private.admin_has_permission('hotel_media_review')));
DROP POLICY IF EXISTS "Scoped admins view hotel document files" ON storage.objects;
CREATE POLICY "Scoped admins view hotel document files" ON storage.objects FOR SELECT TO authenticated USING (bucket_id='hotel-documents' AND private.admin_has_permission('hotel_verification'));

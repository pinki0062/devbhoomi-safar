BEGIN;
DROP POLICY advertisement_media_admin_read ON public.advertisement_media;
DROP POLICY advertisement_media_public_approved_read ON public.advertisement_media;
CREATE POLICY advertisement_media_public_approved_read ON public.advertisement_media FOR SELECT TO anon
USING (EXISTS (SELECT 1 FROM public.ads a WHERE a.id=advertisement_media.ad_id AND a.active=true AND a.approval_status='approved' AND a.start_at<=now() AND a.end_at>=now()));
CREATE POLICY advertisement_media_authenticated_read ON public.advertisement_media FOR SELECT TO authenticated
USING (is_active_devboomi_admin() OR EXISTS (SELECT 1 FROM public.ads a WHERE a.id=advertisement_media.ad_id AND a.active=true AND a.approval_status='approved' AND a.start_at<=now() AND a.end_at>=now()));

DROP POLICY "Customers view approved hotel images" ON public.hotel_images;
DROP POLICY merged_hotel_images_select_authenticated ON public.hotel_images;
CREATE POLICY "Customers view approved hotel images" ON public.hotel_images FOR SELECT TO anon
USING (approval_status='approved' AND EXISTS (SELECT 1 FROM public.hotels h WHERE h.id=hotel_images.hotel_id AND h.approval_status='approved'));
CREATE POLICY hotel_images_authenticated_read ON public.hotel_images FOR SELECT TO authenticated
USING ((approval_status='approved' AND EXISTS (SELECT 1 FROM public.hotels h WHERE h.id=hotel_images.hotel_id AND h.approval_status='approved')) OR private.admin_has_permission('hotel_media_review') OR owner_id=(SELECT auth.uid()));

DROP POLICY "Public can view approved hotel rooms" ON public.hotel_rooms;
DROP POLICY merged_hotel_rooms_select_authenticated ON public.hotel_rooms;
CREATE POLICY "Public can view approved hotel rooms" ON public.hotel_rooms FOR SELECT TO anon
USING (active=true AND EXISTS (SELECT 1 FROM public.hotels h WHERE h.id=hotel_rooms.hotel_id AND h.approval_status='approved'));
CREATE POLICY hotel_rooms_authenticated_read ON public.hotel_rooms FOR SELECT TO authenticated
USING ((active=true AND EXISTS (SELECT 1 FROM public.hotels h WHERE h.id=hotel_rooms.hotel_id AND h.approval_status='approved')) OR private.admin_has_permission('hotel_verification') OR EXISTS (SELECT 1 FROM public.hotels h WHERE h.id=hotel_rooms.hotel_id AND h.owner_id=(SELECT auth.uid())));

DROP POLICY "Public can view approved hotels" ON public.hotels;
DROP POLICY merged_hotels_select_authenticated ON public.hotels;
CREATE POLICY "Public can view approved hotels" ON public.hotels FOR SELECT TO anon USING (approval_status='approved');
CREATE POLICY hotels_authenticated_read ON public.hotels FOR SELECT TO authenticated
USING (approval_status='approved' OR private.admin_has_permission('hotel_verification') OR owner_id=(SELECT auth.uid()));

DROP POLICY "Public can view visible reviews" ON public.reviews;
DROP POLICY merged_reviews_select_authenticated ON public.reviews;
CREATE POLICY "Public can view visible reviews" ON public.reviews FOR SELECT TO anon USING (visibility=true);
CREATE POLICY reviews_authenticated_read ON public.reviews FOR SELECT TO authenticated
USING (visibility=true OR private.admin_has_permission('reports') OR reviewer_id=(SELECT auth.uid()));

DROP POLICY "Public can view approved room inventory" ON public.room_inventory;
DROP POLICY merged_room_inventory_select_authenticated ON public.room_inventory;
CREATE POLICY "Public can view approved room inventory" ON public.room_inventory FOR SELECT TO anon
USING (EXISTS (SELECT 1 FROM public.hotel_rooms r JOIN public.hotels h ON h.id=r.hotel_id WHERE r.id=room_inventory.room_id AND r.active=true AND h.approval_status='approved'));
CREATE POLICY room_inventory_authenticated_read ON public.room_inventory FOR SELECT TO authenticated
USING (EXISTS (SELECT 1 FROM public.hotel_rooms r JOIN public.hotels h ON h.id=r.hotel_id WHERE r.id=room_inventory.room_id AND r.active=true AND h.approval_status='approved') OR private.admin_has_permission('hotel_verification') OR EXISTS (SELECT 1 FROM public.hotel_rooms r JOIN public.hotels h ON h.id=r.hotel_id WHERE r.id=room_inventory.room_id AND h.owner_id=(SELECT auth.uid())));

DROP POLICY tourism_destinations_admin_read ON public.tourism_destinations;
DROP POLICY tourism_destinations_public_read ON public.tourism_destinations;
CREATE POLICY tourism_destinations_public_read ON public.tourism_destinations FOR SELECT TO anon USING (status='published');
CREATE POLICY tourism_destinations_authenticated_read ON public.tourism_destinations FOR SELECT TO authenticated
USING (status='published' OR private.admin_has_permission('tourism_management'));
COMMIT;

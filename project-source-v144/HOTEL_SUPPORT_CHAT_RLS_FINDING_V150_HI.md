# Hotel Support Chat RLS Finding v150

Live read-only audit (01 Dec 2026): hotel_support_threads allows owner SELECT/INSERT, but UPDATE is limited to admins with hotel_support permission. No user-defined updated_at trigger was found on hotel_support_threads or hotel_support_messages. sendHotelSupportMessage inserts the message then attempts a direct thread UPDATE; that update is denied for owners by RLS and its error is ignored. Result: message may save while thread updated_at remains stale, affecting thread ordering.

Recommended fix: server-side trigger or narrowly scoped SECURITY DEFINER RPC with fixed search_path and strict owner/admin boundary. No live DDL/policy change was made in this audit.

Also checked: admin_update_parcel_booking, admin_set_driver_status, admin_set_hotel_document_status, admin_set_tour_package_status, admin_list_tour_packages and admin_save_tour_package have anon EXECUTE=false and authenticated EXECUTE=true; Admin permission checks exist in function definitions. create_tour_booking is authenticated-only and checks auth.uid() and approved/active package. No E2E tests or payment changes were made.
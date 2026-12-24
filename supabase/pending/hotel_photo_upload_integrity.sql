-- Apply only to the approved staging project after checking for duplicate paths.
-- Existing private hotel-images bucket, allowlisted MIME types and RLS are unchanged.
create unique index if not exists hotel_images_storage_path_unique
  on public.hotel_images (storage_path);

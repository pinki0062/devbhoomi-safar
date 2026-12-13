-- A single uploaded creative may be attached to multiple ads in a batch.
ALTER TABLE public.advertisement_media
  DROP CONSTRAINT IF EXISTS advertisement_media_storage_path_key;

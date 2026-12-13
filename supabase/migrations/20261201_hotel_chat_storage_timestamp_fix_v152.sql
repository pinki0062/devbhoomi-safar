-- v152: secure hotel chat timestamps, attachment path policy and bucket limits
CREATE OR REPLACE FUNCTION public.touch_hotel_support_thread()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  UPDATE public.hotel_support_threads
     SET updated_at = now()
   WHERE id = NEW.thread_id;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.touch_hotel_support_thread() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS hotel_support_message_touch_thread ON public.hotel_support_messages;
CREATE TRIGGER hotel_support_message_touch_thread
AFTER INSERT ON public.hotel_support_messages
FOR EACH ROW EXECUTE FUNCTION public.touch_hotel_support_thread();

DROP POLICY IF EXISTS hotel_chat_storage_insert ON storage.objects;
CREATE POLICY hotel_chat_storage_insert
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'hotel-chat-private'
  AND (storage.foldername(name))[2] = auth.uid()::text
  AND EXISTS (
    SELECT 1 FROM public.hotel_support_threads t
    WHERE t.id::text = (storage.foldername(name))[1]
      AND t.status = 'open'
      AND (t.owner_id = auth.uid() OR private.admin_has_permission('hotel_support'))
  )
);

UPDATE storage.buckets SET public = false, file_size_limit = 10485760,
  allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp']
WHERE id = 'hotel-images';
UPDATE storage.buckets SET public = false, file_size_limit = 10485760,
  allowed_mime_types = ARRAY['application/pdf','image/jpeg','image/png','image/webp']
WHERE id = 'hotel-documents';
UPDATE storage.buckets SET public = false, file_size_limit = 10485760,
  allowed_mime_types = ARRAY['image/jpeg','image/png','image/webp','application/pdf','text/plain','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document']
WHERE id = 'hotel-chat-private';

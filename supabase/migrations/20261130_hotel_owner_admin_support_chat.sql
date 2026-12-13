-- Hotel Owner <-> Admin private support chat backend.
-- Apply after the admin permission_set migration.
CREATE OR REPLACE FUNCTION public.admin_has_permission(p_permission text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'public', 'pg_temp' AS $$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.admin_accounts aa
    WHERE aa.user_id = auth.uid() AND aa.active = true
      AND (aa.admin_level = 'owner' OR (
        aa.admin_level = 'operator'
        AND jsonb_typeof(aa.permission_set) = 'array'
        AND aa.permission_set ? p_permission
      ))
  );
$$;
REVOKE ALL ON FUNCTION public.admin_has_permission(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_has_permission(text) TO authenticated;

CREATE TABLE IF NOT EXISTS public.hotel_support_threads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  hotel_id uuid NOT NULL REFERENCES public.hotels(id) ON DELETE CASCADE,
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT hotel_support_threads_one_per_hotel UNIQUE (hotel_id)
);
CREATE TABLE IF NOT EXISTS public.hotel_support_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id uuid NOT NULL REFERENCES public.hotel_support_threads(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  body text, attachment_path text, attachment_name text, attachment_mime text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT hotel_support_message_has_content CHECK (
    nullif(trim(coalesce(body,'')), '') IS NOT NULL OR attachment_path IS NOT NULL
  )
);
CREATE INDEX IF NOT EXISTS hotel_support_messages_thread_created_idx
  ON public.hotel_support_messages(thread_id, created_at);
CREATE INDEX IF NOT EXISTS hotel_support_threads_owner_updated_idx
  ON public.hotel_support_threads(owner_id, updated_at DESC);
ALTER TABLE public.hotel_support_threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.hotel_support_messages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS hotel_support_threads_read ON public.hotel_support_threads;
CREATE POLICY hotel_support_threads_read ON public.hotel_support_threads
FOR SELECT TO authenticated USING (owner_id = auth.uid() OR public.admin_has_permission('hotel_support'));
DROP POLICY IF EXISTS hotel_support_threads_owner_insert ON public.hotel_support_threads;
CREATE POLICY hotel_support_threads_owner_insert ON public.hotel_support_threads
FOR INSERT TO authenticated WITH CHECK (owner_id = auth.uid() AND EXISTS (
  SELECT 1 FROM public.hotels h WHERE h.id = hotel_id AND h.owner_id = auth.uid()
));
DROP POLICY IF EXISTS hotel_support_threads_admin_update ON public.hotel_support_threads;
CREATE POLICY hotel_support_threads_admin_update ON public.hotel_support_threads
FOR UPDATE TO authenticated USING (public.admin_has_permission('hotel_support'))
WITH CHECK (public.admin_has_permission('hotel_support'));
DROP POLICY IF EXISTS hotel_support_messages_read ON public.hotel_support_messages;
CREATE POLICY hotel_support_messages_read ON public.hotel_support_messages
FOR SELECT TO authenticated USING (EXISTS (
  SELECT 1 FROM public.hotel_support_threads t WHERE t.id = thread_id
  AND (t.owner_id = auth.uid() OR public.admin_has_permission('hotel_support'))
));
DROP POLICY IF EXISTS hotel_support_messages_insert ON public.hotel_support_messages;
CREATE POLICY hotel_support_messages_insert ON public.hotel_support_messages
FOR INSERT TO authenticated WITH CHECK (sender_id = auth.uid() AND EXISTS (
  SELECT 1 FROM public.hotel_support_threads t WHERE t.id = thread_id AND t.status = 'open'
  AND (t.owner_id = auth.uid() OR public.admin_has_permission('hotel_support'))
));
CREATE OR REPLACE FUNCTION public.touch_hotel_support_thread()
RETURNS trigger LANGUAGE plpgsql SET search_path TO 'public','pg_temp' AS $$
BEGIN UPDATE public.hotel_support_threads SET updated_at = now() WHERE id = NEW.thread_id; RETURN NEW; END;
$$;
DROP TRIGGER IF EXISTS hotel_support_message_touch_thread ON public.hotel_support_messages;
CREATE TRIGGER hotel_support_message_touch_thread AFTER INSERT ON public.hotel_support_messages
FOR EACH ROW EXECUTE FUNCTION public.touch_hotel_support_thread();
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('hotel-chat-private','hotel-chat-private',false,10485760,
 ARRAY['image/jpeg','image/png','image/webp','application/pdf','text/plain','application/msword',
 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
ON CONFLICT (id) DO UPDATE SET public = false, file_size_limit = 10485760,
 allowed_mime_types = EXCLUDED.allowed_mime_types;
DROP POLICY IF EXISTS hotel_chat_storage_insert ON storage.objects;
CREATE POLICY hotel_chat_storage_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK (
 bucket_id = 'hotel-chat-private' AND (storage.foldername(name))[2] = auth.uid()::text
 AND EXISTS (SELECT 1 FROM public.hotel_support_threads t WHERE t.id::text = (storage.foldername(name))[1]
 AND t.status = 'open' AND (t.owner_id = auth.uid() OR public.admin_has_permission('hotel_support')))
);
DROP POLICY IF EXISTS hotel_chat_storage_read ON storage.objects;
CREATE POLICY hotel_chat_storage_read ON storage.objects FOR SELECT TO authenticated USING (
 bucket_id = 'hotel-chat-private' AND EXISTS (
 SELECT 1 FROM public.hotel_support_threads t WHERE t.id::text = (storage.foldername(name))[1]
 AND (t.owner_id = auth.uid() OR public.admin_has_permission('hotel_support')))
);
ALTER TABLE public.hotel_support_threads REPLICA IDENTITY FULL;
ALTER TABLE public.hotel_support_messages REPLICA IDENTITY FULL;
ALTER PUBLICATION supabase_realtime ADD TABLE public.hotel_support_threads;
ALTER PUBLICATION supabase_realtime ADD TABLE public.hotel_support_messages;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;
CREATE OR REPLACE FUNCTION private.admin_has_permission(p_permission text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public','pg_temp' AS $$
 SELECT auth.uid() IS NOT NULL AND EXISTS(SELECT 1 FROM public.admin_accounts aa WHERE aa.user_id=auth.uid() AND aa.active=true AND (aa.admin_level='owner' OR (aa.admin_level='operator' AND jsonb_typeof(aa.permission_set)='array' AND aa.permission_set ? p_permission)));
$$;
REVOKE ALL ON FUNCTION private.admin_has_permission(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION private.admin_has_permission(text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_has_permission(text) FROM PUBLIC,authenticated;
DROP POLICY IF EXISTS hotel_support_threads_read ON public.hotel_support_threads;
CREATE POLICY hotel_support_threads_read ON public.hotel_support_threads FOR SELECT TO authenticated USING(owner_id=auth.uid() OR private.admin_has_permission('hotel_support'));
DROP POLICY IF EXISTS hotel_support_threads_admin_update ON public.hotel_support_threads;
CREATE POLICY hotel_support_threads_admin_update ON public.hotel_support_threads FOR UPDATE TO authenticated USING(private.admin_has_permission('hotel_support')) WITH CHECK(private.admin_has_permission('hotel_support'));
DROP POLICY IF EXISTS hotel_support_messages_read ON public.hotel_support_messages;
CREATE POLICY hotel_support_messages_read ON public.hotel_support_messages FOR SELECT TO authenticated USING(EXISTS(SELECT 1 FROM public.hotel_support_threads t WHERE t.id=thread_id AND (t.owner_id=auth.uid() OR private.admin_has_permission('hotel_support'))));
DROP POLICY IF EXISTS hotel_support_messages_insert ON public.hotel_support_messages;
CREATE POLICY hotel_support_messages_insert ON public.hotel_support_messages FOR INSERT TO authenticated WITH CHECK(sender_id=auth.uid() AND EXISTS(SELECT 1 FROM public.hotel_support_threads t WHERE t.id=thread_id AND t.status='open' AND (t.owner_id=auth.uid() OR private.admin_has_permission('hotel_support'))));
DROP POLICY IF EXISTS hotel_chat_storage_insert ON storage.objects;
CREATE POLICY hotel_chat_storage_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='hotel-chat-private' AND (storage.foldername(name))[2]=auth.uid()::text AND EXISTS(SELECT 1 FROM public.hotel_support_threads t WHERE t.id::text=(storage.foldername(name))[1] AND t.status='open' AND (t.owner_id=auth.uid() OR private.admin_has_permission('hotel_support'))));
DROP POLICY IF EXISTS hotel_chat_storage_read ON storage.objects;
CREATE POLICY hotel_chat_storage_read ON storage.objects FOR SELECT TO authenticated USING(bucket_id='hotel-chat-private' AND EXISTS(SELECT 1 FROM public.hotel_support_threads t WHERE t.id::text=(storage.foldername(name))[1] AND (t.owner_id=auth.uid() OR private.admin_has_permission('hotel_support'))));

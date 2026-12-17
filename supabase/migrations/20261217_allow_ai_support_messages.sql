alter table public.support_messages drop constraint if exists support_messages_sender_role_check;
alter table public.support_messages add constraint support_messages_sender_role_check
  check (sender_role = any (array['customer','driver','hotel','admin','ai']::text[]));

-- Hotel Owner <-> Admin support chat. Run in Supabase SQL Editor.
create table if not exists public.hotel_support_threads (
  id uuid primary key default gen_random_uuid(),
  hotel_id uuid not null references public.hotels(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'open' check (status in ('open','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (hotel_id)
);

create table if not exists public.hotel_support_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.hotel_support_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text,
  attachment_path text,
  attachment_name text,
  attachment_mime text,
  created_at timestamptz not null default now(),
  constraint hotel_support_message_has_content check (
    nullif(trim(coalesce(body,'')), '') is not null or attachment_path is not null
  )
);

create index if not exists hotel_support_messages_thread_created_idx
  on public.hotel_support_messages(thread_id, created_at);
create index if not exists hotel_support_threads_owner_updated_idx
  on public.hotel_support_threads(owner_id, updated_at desc);

alter table public.hotel_support_threads enable row level security;
alter table public.hotel_support_messages enable row level security;

-- Active admin accounts and the hotel owner may read the thread.
drop policy if exists hotel_support_threads_read on public.hotel_support_threads;
create policy hotel_support_threads_read on public.hotel_support_threads
for select to authenticated using (
  owner_id = auth.uid()
  or exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
);

drop policy if exists hotel_support_threads_owner_insert on public.hotel_support_threads;
create policy hotel_support_threads_owner_insert on public.hotel_support_threads
for insert to authenticated with check (
  owner_id = auth.uid()
  and exists (select 1 from public.hotels h where h.id = hotel_id and h.owner_id = auth.uid())
);

drop policy if exists hotel_support_threads_admin_update on public.hotel_support_threads;
create policy hotel_support_threads_admin_update on public.hotel_support_threads
for update to authenticated using (
  exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
) with check (
  exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
);

drop policy if exists hotel_support_messages_read on public.hotel_support_messages;
create policy hotel_support_messages_read on public.hotel_support_messages
for select to authenticated using (
  exists (
    select 1 from public.hotel_support_threads t
    where t.id = thread_id and (
      t.owner_id = auth.uid()
      or exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
    )
  )
);

drop policy if exists hotel_support_messages_insert on public.hotel_support_messages;
create policy hotel_support_messages_insert on public.hotel_support_messages
for insert to authenticated with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.hotel_support_threads t
    where t.id = thread_id and (
      t.owner_id = auth.uid()
      or exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
    )
  )
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('hotel-chat-private', 'hotel-chat-private', false, 10485760,
  array['image/jpeg','image/png','image/webp','application/pdf','text/plain',
  'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
on conflict (id) do update set public = false, file_size_limit = 10485760;

drop policy if exists hotel_chat_storage_insert on storage.objects;
create policy hotel_chat_storage_insert on storage.objects
for insert to authenticated with check (
  bucket_id = 'hotel-chat-private' and (storage.foldername(name))[1] = auth.uid()::text
);
drop policy if exists hotel_chat_storage_read on storage.objects;
create policy hotel_chat_storage_read on storage.objects
for select to authenticated using (
  bucket_id = 'hotel-chat-private' and (
    (storage.foldername(name))[1] = auth.uid()::text
    or exists (select 1 from public.admin_accounts a where a.user_id = auth.uid() and a.active = true)
  )
);

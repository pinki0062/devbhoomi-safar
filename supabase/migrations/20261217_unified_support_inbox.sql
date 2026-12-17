-- Devbhoomi Safar: unified private support inbox for Customer, Driver and Hotel Owner.
-- Additive migration: leaves the existing hotel_support_* chat untouched.
create table if not exists public.support_threads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  user_role text not null check (user_role in ('customer','driver','hotel')),
  subject text not null default 'General Support' check (char_length(trim(subject)) between 1 and 120),
  status text not null default 'pending' check (status in ('pending','in_progress','resolved')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_message_at timestamptz not null default now()
);

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.support_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  sender_role text not null check (sender_role in ('customer','driver','hotel','admin')),
  body text not null check (char_length(trim(body)) between 1 and 5000),
  created_at timestamptz not null default now()
);

create index if not exists support_threads_user_updated_idx
  on public.support_threads(user_id, updated_at desc);
create index if not exists support_threads_inbox_idx
  on public.support_threads(status, last_message_at desc);
create index if not exists support_messages_thread_created_idx
  on public.support_messages(thread_id, created_at);

alter table public.support_threads enable row level security;
alter table public.support_messages enable row level security;

drop policy if exists support_threads_read_own_or_admin on public.support_threads;
create policy support_threads_read_own_or_admin on public.support_threads
for select to authenticated using (
  user_id = auth.uid() or public.admin_has_permission('hotel_support')
);

drop policy if exists support_threads_create_self on public.support_threads;
create policy support_threads_create_self on public.support_threads
for insert to authenticated with check (
  user_id = auth.uid()
  and user_role = case
    when exists (select 1 from public.driver_profiles d where d.user_id = auth.uid()) then 'driver'
    when exists (select 1 from public.hotels h where h.owner_id = auth.uid()) then 'hotel'
    else 'customer'
  end
);

drop policy if exists support_threads_admin_update on public.support_threads;
create policy support_threads_admin_update on public.support_threads
for update to authenticated using (public.admin_has_permission('hotel_support'))
with check (public.admin_has_permission('hotel_support'));

drop policy if exists support_messages_read_own_or_admin on public.support_messages;
create policy support_messages_read_own_or_admin on public.support_messages
for select to authenticated using (
  exists (select 1 from public.support_threads t
    where t.id = thread_id
      and (t.user_id = auth.uid() or public.admin_has_permission('hotel_support')))
);

drop policy if exists support_messages_insert_open_thread on public.support_messages;
create policy support_messages_insert_open_thread on public.support_messages
for insert to authenticated with check (
  sender_id = auth.uid()
  and exists (select 1 from public.support_threads t
    where t.id = thread_id and t.status <> 'resolved'
      and (t.user_id = auth.uid() or public.admin_has_permission('hotel_support')))
  and sender_role = case
    when public.admin_has_permission('hotel_support') then 'admin'
    when exists (select 1 from public.driver_profiles d where d.user_id = auth.uid()) then 'driver'
    when exists (select 1 from public.hotels h where h.owner_id = auth.uid()) then 'hotel'
    else 'customer'
  end
);

create or replace function public.touch_support_thread_on_message()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
begin
  update public.support_threads
    set updated_at = now(), last_message_at = now(),
        status = case when new.sender_role = 'admin' and status = 'pending'
                      then 'in_progress' else status end
    where id = new.thread_id;
  return new;
end;
$$;
revoke all on function public.touch_support_thread_on_message() from public, anon, authenticated;
drop trigger if exists support_message_touch_thread on public.support_messages;
create trigger support_message_touch_thread after insert on public.support_messages
for each row execute function public.touch_support_thread_on_message();

alter table public.support_threads replica identity full;
alter table public.support_messages replica identity full;
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'support_threads'
  ) then alter publication supabase_realtime add table public.support_threads; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'support_messages'
  ) then alter publication supabase_realtime add table public.support_messages; end if;
end $$;

-- Booking-scoped in-app chat: only the customer and the owning hotel partner can read/write.
create table if not exists public.hotel_booking_chat_threads (
  id uuid primary key default gen_random_uuid(),
  booking_group_id uuid not null unique references public.hotel_booking_groups(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.hotel_booking_chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.hotel_booking_chat_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index if not exists hotel_booking_chat_messages_thread_created_idx
  on public.hotel_booking_chat_messages(thread_id, created_at);

alter table public.hotel_booking_chat_threads enable row level security;
alter table public.hotel_booking_chat_messages enable row level security;

drop policy if exists hotel_booking_chat_threads_select_participants on public.hotel_booking_chat_threads;
create policy hotel_booking_chat_threads_select_participants on public.hotel_booking_chat_threads
for select to authenticated using (
  exists (select 1 from public.hotel_booking_groups b join public.hotels h on h.id=b.hotel_id
    where b.id=booking_group_id and auth.uid() in (b.customer_id,h.owner_id)
      and b.booking_status in ('pending','confirmed'))
);

drop policy if exists hotel_booking_chat_messages_select_participants on public.hotel_booking_chat_messages;
create policy hotel_booking_chat_messages_select_participants on public.hotel_booking_chat_messages
for select to authenticated using (
  exists (select 1 from public.hotel_booking_chat_threads t
    join public.hotel_booking_groups b on b.id=t.booking_group_id
    join public.hotels h on h.id=b.hotel_id
    where t.id=thread_id and auth.uid() in (b.customer_id,h.owner_id)
      and b.booking_status in ('pending','confirmed'))
);

drop policy if exists hotel_booking_chat_messages_insert_participants on public.hotel_booking_chat_messages;
create policy hotel_booking_chat_messages_insert_participants on public.hotel_booking_chat_messages
for insert to authenticated with check (
  sender_id=auth.uid() and char_length(btrim(body)) between 1 and 4000
  and exists (select 1 from public.hotel_booking_chat_threads t
    join public.hotel_booking_groups b on b.id=t.booking_group_id
    join public.hotels h on h.id=b.hotel_id
    where t.id=thread_id and auth.uid() in (b.customer_id,h.owner_id)
      and b.booking_status in ('pending','confirmed')
      and (b.booking_status <> 'pending' or b.hold_expires_at is null or b.hold_expires_at > now()))
);

create or replace function public.get_or_create_hotel_booking_chat(p_booking_group_id uuid)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_thread uuid;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if not exists (select 1 from public.hotel_booking_groups b join public.hotels h on h.id=b.hotel_id
    where b.id=p_booking_group_id and auth.uid() in (b.customer_id,h.owner_id)
      and b.booking_status in ('pending','confirmed')
      and (b.booking_status <> 'pending' or b.hold_expires_at is null or b.hold_expires_at > now())) then
    raise exception 'Chat is available only to active booking participants';
  end if;
  insert into public.hotel_booking_chat_threads(booking_group_id) values(p_booking_group_id)
    on conflict(booking_group_id) do update set updated_at=now() returning id into v_thread;
  return v_thread;
end; $$;
revoke all on function public.get_or_create_hotel_booking_chat(uuid) from public;
grant execute on function public.get_or_create_hotel_booking_chat(uuid) to authenticated;

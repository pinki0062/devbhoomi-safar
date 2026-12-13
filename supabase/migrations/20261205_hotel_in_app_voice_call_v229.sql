-- In-app Hotel booking voice-call signaling. No phone numbers are stored or exposed.
create table if not exists public.hotel_booking_calls (
  id uuid primary key default gen_random_uuid(),
  booking_group_id uuid not null references public.hotel_booking_groups(id) on delete cascade,
  caller_id uuid not null references auth.users(id) on delete cascade,
  callee_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'ringing' check (status in ('ringing','accepted','rejected','ended','missed','failed')),
  created_at timestamptz not null default now(), answered_at timestamptz, ended_at timestamptz,
  constraint hotel_booking_calls_distinct_users check (caller_id <> callee_id)
);
create index if not exists hotel_booking_calls_callee_status_idx on public.hotel_booking_calls(callee_id,status,created_at desc);
create index if not exists hotel_booking_calls_booking_idx on public.hotel_booking_calls(booking_group_id,created_at desc);

create table if not exists public.hotel_booking_call_signals (
  id bigint generated always as identity primary key,
  call_id uuid not null references public.hotel_booking_calls(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  signal_type text not null check (signal_type in ('offer','answer','ice_candidate','hangup')),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint hotel_booking_call_signals_distinct_users check (sender_id <> recipient_id)
);
create index if not exists hotel_booking_call_signals_call_idx on public.hotel_booking_call_signals(call_id,id);

alter table public.hotel_booking_calls enable row level security;
alter table public.hotel_booking_call_signals enable row level security;

create policy hotel_calls_select_participants on public.hotel_booking_calls
for select to authenticated using (
  auth.uid() in (caller_id,callee_id)
  and exists (select 1 from public.hotel_booking_groups b join public.hotels h on h.id=b.hotel_id
    where b.id=booking_group_id and auth.uid() in (b.customer_id,h.owner_id)
      and b.booking_status in ('pending','confirmed')
      and (b.booking_status <> 'pending' or b.hold_expires_at is null or b.hold_expires_at > now()))
);
create policy hotel_calls_insert_participant on public.hotel_booking_calls
for insert to authenticated with check (
  caller_id=auth.uid() and status='ringing'
  and exists (select 1 from public.hotel_booking_groups b join public.hotels h on h.id=b.hotel_id
    where b.id=booking_group_id
      and ((b.customer_id=auth.uid() and h.owner_id=callee_id) or (h.owner_id=auth.uid() and b.customer_id=callee_id))
      and b.booking_status in ('pending','confirmed')
      and (b.booking_status <> 'pending' or b.hold_expires_at is null or b.hold_expires_at > now()))
);
create policy hotel_calls_update_participants on public.hotel_booking_calls
for update to authenticated using (
  auth.uid() in (caller_id,callee_id)
  and exists (select 1 from public.hotel_booking_groups b where b.id=booking_group_id and b.booking_status in ('pending','confirmed'))
) with check (auth.uid() in (caller_id,callee_id) and status in ('accepted','rejected','ended','missed','failed','ringing'));

create policy hotel_call_signals_select_participants on public.hotel_booking_call_signals
for select to authenticated using (
  auth.uid() in (sender_id,recipient_id)
  and exists (select 1 from public.hotel_booking_calls c join public.hotel_booking_groups b on b.id=c.booking_group_id
    where c.id=call_id and auth.uid() in (c.caller_id,c.callee_id) and b.booking_status in ('pending','confirmed'))
);
create policy hotel_call_signals_insert_participants on public.hotel_booking_call_signals
for insert to authenticated with check (
  sender_id=auth.uid()
  and exists (select 1 from public.hotel_booking_calls c join public.hotel_booking_groups b on b.id=c.booking_group_id
    where c.id=call_id and c.status in ('ringing','accepted') and b.booking_status in ('pending','confirmed')
      and ((sender_id=c.caller_id and recipient_id=c.callee_id) or (sender_id=c.callee_id and recipient_id=c.caller_id)))
);

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='hotel_booking_calls') then
    alter publication supabase_realtime add table public.hotel_booking_calls;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='hotel_booking_call_signals') then
    alter publication supabase_realtime add table public.hotel_booking_call_signals;
  end if;
end $$;

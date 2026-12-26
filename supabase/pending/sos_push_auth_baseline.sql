-- Minimal domain schema for the disposable REAL Supabase Auth/PostgREST stack only.
-- The stack supplies auth.users, auth.sessions, auth.refresh_tokens and all API roles.
-- Never run on a linked project. No data from the user's staging or production.
create schema if not exists private;
create table public.admin_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  admin_level text not null,
  active boolean not null default true,
  permission_set jsonb not null default '[]'::jsonb
);
alter table public.admin_accounts enable row level security;
revoke all on public.admin_accounts from public, anon, authenticated;
create table public.sos_incidents (
  id uuid primary key default gen_random_uuid(),
  source text not null,
  status text not null default 'open',
  created_at timestamptz not null default clock_timestamp()
);
alter table public.sos_incidents enable row level security;
revoke all on public.sos_incidents from public, anon, authenticated;

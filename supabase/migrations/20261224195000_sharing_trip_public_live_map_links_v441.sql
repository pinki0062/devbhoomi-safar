-- Secure, revocable public live-map links for confirmed Sharing Taxi passengers.
-- Public tokens are random 256-bit secrets; only SHA-256 hashes are stored.
create table if not exists public.shared_taxi_public_location_shares (
  token_hash text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
  trip_id uuid not null references public.shared_taxi_trips(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  revoked_at timestamptz
);
create index if not exists shared_taxi_public_location_shares_trip_idx
  on public.shared_taxi_public_location_shares(trip_id, expires_at)
  where revoked_at is null;
alter table public.shared_taxi_public_location_shares enable row level security;
revoke all on public.shared_taxi_public_location_shares from public, anon, authenticated;

create or replace function public.customer_create_shared_trip_public_share(p_trip_id uuid, p_token_hash text)
returns timestamptz
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_expiry timestamptz;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_trip_id is null or p_token_hash is null or p_token_hash !~ '^[0-9a-f]{64} raise exception 'Invalid share request'; end if;
  if not exists (
    select 1 from public.shared_taxi_bookings b
    join public.shared_taxi_trips t on t.id=b.trip_id
    where b.trip_id=p_trip_id and b.customer_id=auth.uid()
      and b.status='confirmed' and t.status in ('scheduled','started')
  ) then raise exception 'Only a confirmed passenger on an active trip can share its live map'; end if;
  select least(greatest(now()+interval '2 hours', t.departure_at+interval '12 hours'), now()+interval '48 hours')
    into v_expiry from public.shared_taxi_trips t where t.id=p_trip_id;
  update public.shared_taxi_public_location_shares
    set revoked_at=now()
    where trip_id=p_trip_id and created_by=auth.uid() and revoked_at is null;
  insert into public.shared_taxi_public_location_shares(token_hash,trip_id,created_by,expires_at)
    values(lower(p_token_hash),p_trip_id,auth.uid(),v_expiry);
  return v_expiry;
end;
$$;

create or replace function public.customer_revoke_shared_trip_public_share(p_trip_id uuid)
returns boolean
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  update public.shared_taxi_public_location_shares s set revoked_at=now()
  where s.trip_id=p_trip_id and s.created_by=auth.uid() and s.revoked_at is null;
  return true;
end;
$$;

create or replace function public.revoke_shared_trip_public_links_on_end()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if new.status in ('completed','cancelled') and old.status is distinct from new.status then
    update public.shared_taxi_public_location_shares set revoked_at=coalesce(revoked_at,now())
      where trip_id=new.id and revoked_at is null;
    delete from public.shared_taxi_driver_locations where trip_id=new.id;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_revoke_shared_trip_public_links_on_end on public.shared_taxi_trips;
create trigger trg_revoke_shared_trip_public_links_on_end
after update of status on public.shared_taxi_trips
for each row execute function public.revoke_shared_trip_public_links_on_end();

revoke all on function public.customer_create_shared_trip_public_share(uuid,text) from public, anon;
grant execute on function public.customer_create_shared_trip_public_share(uuid,text) to authenticated;
revoke all on function public.customer_revoke_shared_trip_public_share(uuid) from public, anon;
grant execute on function public.customer_revoke_shared_trip_public_share(uuid) to authenticated;
revoke all on function public.public_get_shared_trip_live_location(text) from public;
grant execute on function public.public_get_shared_trip_live_location(text) to anon, authenticated;
revoke all on function public.revoke_shared_trip_public_links_on_end() from public, anon, authenticated;
 then raise exception 'Invalid share request'; end if;
  if not exists (
    select 1 from public.shared_taxi_bookings b
    join public.shared_taxi_trips t on t.id=b.trip_id
    where b.trip_id=p_trip_id and b.customer_id=auth.uid()
      and b.status='confirmed' and t.status in ('scheduled','started')
  ) then raise exception 'Only a confirmed passenger on an active trip can share its live map'; end if;
  select least(greatest(now()+interval '2 hours', t.departure_at+interval '12 hours'), now()+interval '48 hours')
    into v_expiry from public.shared_taxi_trips t where t.id=p_trip_id;
  update public.shared_taxi_public_location_shares
    set revoked_at=now()
    where trip_id=p_trip_id and created_by=auth.uid() and revoked_at is null;
  insert into public.shared_taxi_public_location_shares(token_hash,trip_id,created_by,expires_at)
    values(lower(p_token_hash),p_trip_id,auth.uid(),v_expiry);
  return v_expiry;
end;
$$;

create or replace function public.customer_revoke_shared_trip_public_share(p_trip_id uuid)
returns boolean
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  update public.shared_taxi_public_location_shares s set revoked_at=now()
  where s.trip_id=p_trip_id and s.created_by=auth.uid() and s.revoked_at is null;
  return true;
end;
$$;

create or replace function public.public_get_shared_trip_live_location(p_token_hash text)
returns table(latitude double precision, longitude double precision, accuracy_meters double precision, updated_at timestamptz, is_stale boolean)
language sql stable security definer
set search_path = public, pg_temp
as $$
  select l.latitude,l.longitude,l.accuracy_meters,l.updated_at,
    (l.updated_at < now()-interval '45 seconds' or l.expires_at < now()) as is_stale
  from public.shared_taxi_public_location_shares s
  join public.shared_taxi_trips t on t.id=s.trip_id and t.status in ('scheduled','started')
  join public.shared_taxi_driver_locations l on l.trip_id=s.trip_id and l.expires_at>now()
  where s.token_hash=lower(p_token_hash) and p_token_hash ~ '^[0-9a-f]{64}$'
    and s.revoked_at is null and s.expires_at>now()
    and exists(select 1 from public.shared_taxi_bookings b where b.trip_id=t.id and b.status='confirmed')
  limit 1;
$$;

create or replace function public.revoke_shared_trip_public_links_on_end()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if new.status in ('completed','cancelled') and old.status is distinct from new.status then
    update public.shared_taxi_public_location_shares set revoked_at=coalesce(revoked_at,now())
      where trip_id=new.id and revoked_at is null;
    delete from public.shared_taxi_driver_locations where trip_id=new.id;
  end if;
  return new;
end;
$$;
drop trigger if exists trg_revoke_shared_trip_public_links_on_end on public.shared_taxi_trips;
create trigger trg_revoke_shared_trip_public_links_on_end
after update of status on public.shared_taxi_trips
for each row execute function public.revoke_shared_trip_public_links_on_end();

revoke all on function public.customer_create_shared_trip_public_share(uuid,text) from public, anon;
grant execute on function public.customer_create_shared_trip_public_share(uuid,text) to authenticated;
revoke all on function public.customer_revoke_shared_trip_public_share(uuid) from public, anon;
grant execute on function public.customer_revoke_shared_trip_public_share(uuid) to authenticated;
revoke all on function public.public_get_shared_trip_live_location(text) from public;
grant execute on function public.public_get_shared_trip_live_location(text) to anon, authenticated;
revoke all on function public.revoke_shared_trip_public_links_on_end() from public, anon, authenticated;

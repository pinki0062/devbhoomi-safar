-- Devbhoomi Safar v127: Garhwal + Kumaon Tourism Destinations catalog
create table if not exists public.tourism_destinations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null,
  mandal text not null check (mandal in ('garhwal','kumaon')),
  district text not null,
  locality text,
  category text not null check (category in ('temple','religious','lake','waterfall','trek','glacier','valley','wildlife','heritage','village','viewpoint','adventure','other')),
  terrain text not null check (terrain in ('plain','hilly')),
  description text,
  altitude_m integer check (altitude_m is null or altitude_m >= 0),
  road_access text,
  trek_distance_km numeric(7,2) check (trek_distance_km is null or trek_distance_km >= 0),
  latitude numeric(10,7),
  longitude numeric(10,7),
  image_path text,
  source_url text,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tourism_destinations_district_slug_key unique (district, slug),
  constraint tourism_destinations_latitude_check check (latitude is null or latitude between -90 and 90),
  constraint tourism_destinations_longitude_check check (longitude is null or longitude between -180 and 180)
);
create index if not exists tourism_destinations_mandal_district_idx on public.tourism_destinations (mandal, district);
create index if not exists tourism_destinations_public_browse_idx on public.tourism_destinations (status, mandal, district, category);
alter table public.tourism_destinations enable row level security;
revoke all privileges on table public.tourism_destinations from anon, authenticated;
grant select on table public.tourism_destinations to anon;
grant select, insert, update, delete on table public.tourism_destinations to authenticated;
drop policy if exists tourism_destinations_public_read on public.tourism_destinations;
drop policy if exists tourism_destinations_admin_read on public.tourism_destinations;
drop policy if exists tourism_destinations_admin_insert on public.tourism_destinations;
drop policy if exists tourism_destinations_admin_update on public.tourism_destinations;
drop policy if exists tourism_destinations_admin_delete on public.tourism_destinations;
create policy tourism_destinations_public_read on public.tourism_destinations for select to anon, authenticated using (status = 'published');
create policy tourism_destinations_admin_read on public.tourism_destinations for select to authenticated using (private.admin_has_permission('tourism_management'));
create policy tourism_destinations_admin_insert on public.tourism_destinations for insert to authenticated with check (private.admin_has_permission('tourism_management'));
create policy tourism_destinations_admin_update on public.tourism_destinations for update to authenticated using (private.admin_has_permission('tourism_management')) with check (private.admin_has_permission('tourism_management'));
create policy tourism_destinations_admin_delete on public.tourism_destinations for delete to authenticated using (private.admin_has_permission('tourism_management'));
insert into public.tourism_destinations (name, slug, mandal, district, locality, category, terrain, description, altitude_m, road_access, trek_distance_km, status)
values ('सेम मुखेम नागराज मंदिर', 'sem-mukhem-nag-raj-temple', 'garhwal', 'टिहरी गढ़वाल', 'सेम मुखेम', 'temple', 'hilly', 'नागराज देवता को समर्पित प्रसिद्ध मंदिर। खंबा खाल से मंदिर तक पैदल ट्रेक मार्ग बताया जाता है; यात्रा से पहले स्थानीय मार्ग और मौसमी स्थिति की पुष्टि आवश्यक है।', 2903, 'खंबा खाल तक सड़क मार्ग; आगे पैदल मार्ग', 7, 'published')
on conflict (district, slug) do update set name=excluded.name, mandal=excluded.mandal, locality=excluded.locality, category=excluded.category, terrain=excluded.terrain, description=excluded.description, altitude_m=excluded.altitude_m, road_access=excluded.road_access, trek_distance_km=excluded.trek_distance_km, status='published', updated_at=now();

-- Driver-defined terrain rates stored against each registered vehicle.
-- Existing rows remain NULL until the driver updates/re-registers their vehicle.
alter table public.vehicles
  add column if not exists plain_rate_per_km numeric(10,2),
  add column if not exists hill_rate_per_km numeric(10,2);

alter table public.vehicles
  drop constraint if exists vehicles_plain_rate_per_km_positive,
  drop constraint if exists vehicles_hill_rate_per_km_positive;

alter table public.vehicles
  add constraint vehicles_plain_rate_per_km_positive
    check (plain_rate_per_km is null or plain_rate_per_km > 0),
  add constraint vehicles_hill_rate_per_km_positive
    check (hill_rate_per_km is null or hill_rate_per_km > 0);

comment on column public.vehicles.plain_rate_per_km is
  'Driver-defined per-kilometre rate for plain terrain, in INR.';
comment on column public.vehicles.hill_rate_per_km is
  'Driver-defined per-kilometre rate for hilly terrain, in INR.';

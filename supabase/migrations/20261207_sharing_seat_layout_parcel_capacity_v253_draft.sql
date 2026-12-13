-- Devbhoomi Safar v253 — DRAFT ONLY
-- Adds vehicle-specific seat definitions and per-trip seat/cargo inventory.
-- Do NOT apply to production until the matching RPC migration and QA are complete.
-- Legacy trips are intentionally not backfilled with invented seat numbers.

begin;

create table if not exists public.vehicle_seat_layouts (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  seat_code text not null check (length(trim(seat_code)) between 1 and 12),
  seat_zone text not null check (seat_zone in ('front','middle','rear')),
  row_number integer not null check (row_number > 0),
  position_label text not null,
  is_passenger_seat boolean not null default true,
  is_admin_approved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (vehicle_id, seat_code),
  check (is_passenger_seat = true)
);
comment on table public.vehicle_seat_layouts is
  'Admin-approved passenger seat definitions per physical vehicle. Driver seat must never be inserted.';

create table if not exists public.sharing_trip_seat_inventory (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.shared_taxi_trips(id) on delete cascade,
  seat_code text not null,
  seat_zone text not null check (seat_zone in ('front','middle','rear')),
  seat_status text not null default 'available'
    check (seat_status in ('available','pending','confirmed','parcel_reserved','closed')),
  booking_id uuid references public.shared_taxi_bookings(id) on delete set null,
  surcharge_inr numeric(10,2) not null default 0 check (surcharge_inr >= 0),
  updated_at timestamptz not null default now(),
  unique (trip_id, seat_code),
  check ((seat_status in ('pending','confirmed')) = (booking_id is not null))
);
comment on table public.sharing_trip_seat_inventory is
  'Immutable per-trip snapshot of offered seats; unique trip/seat prevents duplicate allocation.';

create table if not exists public.sharing_trip_cargo_zones (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.shared_taxi_trips(id) on delete cascade,
  zone_code text not null,
  max_weight_kg numeric(10,2) check (max_weight_kg is null or max_weight_kg > 0),
  max_volume_l numeric(10,2) check (max_volume_l is null or max_volume_l > 0),
  max_length_cm numeric(10,2) check (max_length_cm is null or max_length_cm > 0),
  max_width_cm numeric(10,2) check (max_width_cm is null or max_width_cm > 0),
  max_height_cm numeric(10,2) check (max_height_cm is null or max_height_cm > 0),
  zone_status text not null default 'open' check (zone_status in ('open','reserved','closed')),
  created_at timestamptz not null default now(),
  unique (trip_id, zone_code)
);

alter table public.parcel_bookings
  add column if not exists sharing_trip_id uuid references public.shared_taxi_trips(id) on delete set null,
  add column if not exists cargo_zone_id uuid references public.sharing_trip_cargo_zones(id) on delete set null,
  add column if not exists driver_review_status text not null default 'not_required'
    check (driver_review_status in ('not_required','pending','accepted','rejected','cancelled')),
  add column if not exists weight_kg numeric(10,2),
  add column if not exists length_cm numeric(10,2),
  add column if not exists width_cm numeric(10,2),
  add column if not exists height_cm numeric(10,2),
  add column if not exists volume_l numeric(10,2),
  add column if not exists allocated_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'parcel_sharing_dimensions_positive'
      and conrelid = 'public.parcel_bookings'::regclass
  ) then
    alter table public.parcel_bookings
      add constraint parcel_sharing_dimensions_positive
      check (
        (weight_kg is null or weight_kg > 0) and
        (length_cm is null or length_cm > 0) and
        (width_cm is null or width_cm > 0) and
        (height_cm is null or height_cm > 0) and
        (volume_l is null or volume_l > 0)
      );
  end if;
end $$;

create index if not exists sharing_trip_seat_inventory_trip_status_idx
  on public.sharing_trip_seat_inventory(trip_id, seat_status);
create index if not exists sharing_trip_cargo_zones_trip_status_idx
  on public.sharing_trip_cargo_zones(trip_id, zone_status);
create index if not exists parcel_bookings_sharing_trip_idx
  on public.parcel_bookings(sharing_trip_id) where sharing_trip_id is not null;

alter table public.vehicle_seat_layouts enable row level security;
alter table public.sharing_trip_seat_inventory enable row level security;
alter table public.sharing_trip_cargo_zones enable row level security;

-- No direct client writes: all inventory changes must go through SECURITY DEFINER RPCs.
-- Read policies and RPC grants are intentionally deferred to the paired security migration.

commit;

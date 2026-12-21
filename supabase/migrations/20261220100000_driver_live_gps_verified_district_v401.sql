-- Driver live GPS district resolution foundation. Branch-only migration; do not apply to production without approval.
alter table public.driver_live_presence
  add column if not exists district text,
  add column if not exists district_verified_at timestamptz,
  add column if not exists district_verified_latitude double precision,
  add column if not exists district_verified_longitude double precision;

-- Prevent the older GPS-only RPC from updating availability without a verified district.
revoke execute on function public.driver_upsert_prebooking_presence(double precision,double precision,double precision) from public,anon,authenticated;

-- Canonicalize vehicle registration numbers before storage and enforce global uniqueness.
-- This migration is source-only until explicitly reviewed and applied to a test/production project.

create or replace function public.normalize_vehicle_registration_number()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.registration_number := upper(
    regexp_replace(coalesce(new.registration_number, ''), '[^A-Za-z0-9]', '', 'g')
  );

  if new.registration_number = '' then
    raise exception 'Vehicle Registration Number जरूरी है।';
  end if;

  return new;
end;
$$;

revoke all on function public.normalize_vehicle_registration_number() from public, anon, authenticated;

drop trigger if exists vehicles_normalize_registration_number on public.vehicles;
create trigger vehicles_normalize_registration_number
before insert or update of registration_number on public.vehicles
for each row execute function public.normalize_vehicle_registration_number();

-- Catch duplicates even if a legacy or external writer supplies separators/case variants.
create unique index if not exists vehicles_registration_number_normalized_uidx
on public.vehicles (
  upper(regexp_replace(registration_number, '[^A-Za-z0-9]', '', 'g'))
);

notify pgrst, 'reload schema';

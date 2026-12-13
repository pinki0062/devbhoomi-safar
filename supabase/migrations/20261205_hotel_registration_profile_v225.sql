-- Additive hotel-owner registration fields. Sensitive identity media remains in private hotel-documents storage.
alter table public.hotels
  add column if not exists category text,
  add column if not exists owner_name text,
  add column if not exists owner_phone text,
  add column if not exists registration_number text,
  add column if not exists facilities jsonb not null default '[]'::jsonb;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'hotels_category_check') then
    alter table public.hotels add constraint hotels_category_check
      check (category is null or category in ('Hotel','Homestay','Lodge','Guest House','Resort','Tent / Camp','Bed & Breakfast (B&B)')) not valid;
  end if;
end $$;
alter table public.hotels validate constraint hotels_category_check;

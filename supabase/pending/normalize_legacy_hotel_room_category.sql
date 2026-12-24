-- Old APK v377 uses a free-text room type. Normalize only known aliases
-- into the existing category whitelist before CHECK constraints run.
-- The original CHECK, ownership RLS, inactive-insert and booking guards remain intact.
begin;
create or replace function private.normalize_legacy_hotel_room_category()
returns trigger
language plpgsql
security invoker
set search_path=''
as $$
declare
  category text;
begin
  category := pg_catalog.btrim(
    pg_catalog.regexp_replace(
      pg_catalog.lower(
        pg_catalog.translate(
          pg_catalog.translate(coalesce(new.room_type,''), U&'\200B\200C\200D\FEFF',''),
          U&'\00A0\2007\202F','   '
        )
      ),
      '[[:space:]_-]+',' ','g'
    )
  );
  new.room_type := case
    when category in ('single','single room','सिंगल','सिंगल रूम','सिंगल कमरा') then 'single'
    when category in ('double','double room','डबल','डबल रूम','डबल कमरा') then 'double'
    when category in ('triple','triple room','ट्रिपल','ट्रिपल रूम','ट्रिपल कमरा') then 'triple'
    when category in ('family','family room','family 4 bed','family 4 bed room','फैमिली','फैमिली रूम','फैमिली कमरा') then 'family'
    when category in ('dormitory','dormitory room','डॉर्मिटरी','डॉरमिटरी') then 'dormitory'
    when category in ('deluxe','delux','deluxe room','delux room','डीलक्स','डिलक्स','डीलक्स रूम','डिलक्स रूम','डीलक्स कमरा','डिलक्स कमरा') then 'deluxe'
    when category in ('super deluxe','superdeluxe','super delux','super deluxe room','super delux room','सुपर डीलक्स','सुपर डिलक्स','सुपर डीलक्स रूम','सुपर डिलक्स रूम') then 'super_deluxe'
    when category in ('extra bed','अतिरिक्त बेड') then 'extra_bed'
    else null
  end;
  if new.room_type is null then
    raise exception using
      errcode='23514',
      message='कमरे की सही श्रेणी लिखें / Choose a valid room category: Single, Double, Triple, Family, Dormitory, Deluxe or Super Deluxe.';
  end if;
  return new;
end;
$$;
revoke all on function private.normalize_legacy_hotel_room_category() from public,anon,authenticated;
create trigger a_normalize_legacy_room_category
before insert or update of room_type on public.hotel_rooms
for each row execute function private.normalize_legacy_hotel_room_category();
commit;

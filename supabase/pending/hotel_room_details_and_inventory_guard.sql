-- Staging first. Backward-compatible for legacy rooms and v377.
begin;
alter table public.hotel_rooms
  add column if not exists max_adults integer,
  add column if not exists max_children integer,
  add column if not exists bed_type text,
  add column if not exists air_conditioned boolean,
  add column if not exists attached_bathroom boolean,
  add column if not exists hot_water boolean,
  add column if not exists gst_included boolean,
  add column if not exists extra_bed_charge numeric,
  add column if not exists room_facilities text[] not null default '{}',
  add column if not exists archived_at timestamptz;
alter table public.hotel_rooms drop constraint hotel_rooms_room_type_check;
alter table public.hotel_rooms add constraint hotel_rooms_room_type_check check(room_type in ('single','double','triple','family','dormitory','extra_bed','deluxe','super_deluxe'));
alter table public.hotel_rooms add constraint hotel_room_details_valid check (
  (max_adults is null and max_children is null and bed_type is null and air_conditioned is null and attached_bathroom is null and hot_water is null and gst_included is null and extra_bed_charge is null)
  or (max_adults is not null and max_adults between 1 and 100 and max_children is not null and max_children between 0 and 100
    and bed_type is not null and bed_type in ('single','double','two_single') and air_conditioned is not null and attached_bathroom is not null
    and hot_water is not null and gst_included is not null and extra_bed_charge is not null and extra_bed_charge between 0 and 999999
    and price_per_night > 0 and price_per_night <= 999999 and total_inventory between 1 and 500 and room_type <> 'extra_bed')
);
alter table public.hotel_rooms add constraint hotel_room_facilities_valid check(room_facilities <@ array['TV','WiFi','Parking','Food','Room Heater','Balcony','River View']::text[] and array_position(room_facilities,null) is null);
alter table public.hotel_rooms add constraint archived_hotel_room_inactive check(archived_at is null or not active);
alter table public.hotel_images add column if not exists room_id uuid references public.hotel_rooms(id);
create index if not exists hotel_images_room_id_idx on public.hotel_images(room_id);

-- Existing RLS checks ownership for UPDATE; grant only fields this screen can edit.
grant update (room_type,total_inventory,price_per_night,active,max_adults,max_children,bed_type,air_conditioned,attached_bathroom,hot_water,gst_included,extra_bed_charge,room_facilities,archived_at)
on public.hotel_rooms to authenticated;

-- Future inventory changes preserve all reservations and existing closed inventory.
-- The row update and inventory changes are atomic. The definer is private and
-- never exposed as an API; only a trigger on owner-RLS-protected rows calls it.
create or replace function private.guard_hotel_room_update() returns trigger
language plpgsql security definer set search_path='' as $$
declare delta integer := 0;
begin
  if TG_OP='UPDATE' then
    if new.hotel_id is distinct from old.hotel_id then raise exception 'Room hotel cannot change'; end if;
    if old.archived_at is not null and new.archived_at is distinct from old.archived_at then raise exception 'Archived rooms cannot be restored here'; end if;
    if old.max_adults is not null and new.max_adults is null then raise exception 'Room details cannot be cleared'; end if;
    if new.total_inventory is distinct from old.total_inventory then
      delta := new.total_inventory-old.total_inventory;
      perform 1 from public.room_inventory where room_id=old.id and stay_date>=current_date order by stay_date for update;
      if exists(select 1 from public.room_inventory where room_id=old.id and stay_date>=current_date and available_count + delta < 0) then
        raise exception 'कमरे कम नहीं कर सकते: भविष्य की Booking या बंद inventory मौजूद है';
      end if;
      update public.room_inventory set available_count=available_count+delta
        where room_id=old.id and stay_date>=current_date;
    end if;
  end if;
  if new.active and new.archived_at is not null then raise exception 'Archived room cannot be active'; end if;
  if new.active and new.max_adults is not null then
    if new.gst_included is not true then raise exception 'GST सहित अंतिम किराया तय होने तक Booking चालू नहीं होगी'; end if;
    if (select count(*) from public.hotel_images where room_id=new.id and approval_status='approved') < 3 then
      raise exception 'Booking चालू करने के लिए इस कमरे की 3 approved photos जरूरी हैं';
    end if;
  end if;
  return new;
end $$;
revoke all on function private.guard_hotel_room_update() from public,anon,authenticated;
create trigger guard_hotel_room_update before insert or update on public.hotel_rooms
for each row execute function private.guard_hotel_room_update();

-- Room photo metadata cannot be attached to another hotel's room; cap 3 current photos.
create or replace function private.guard_room_photo() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.room_id is null then return new; end if;
  if TG_OP='UPDATE' and (new.room_id is distinct from old.room_id or new.hotel_id is distinct from old.hotel_id or new.owner_id is distinct from old.owner_id) then
    raise exception 'Room photo ownership cannot change';
  end if;
  perform 1 from public.hotel_rooms r join public.hotels h on h.id=r.hotel_id
    where r.id=new.room_id and r.hotel_id=new.hotel_id and h.owner_id=new.owner_id and r.archived_at is null for update of r;
  if not found then raise exception 'Photo must belong to this hotel room'; end if;
  if new.approval_status <> 'rejected' and (select count(*) from public.hotel_images where room_id=new.room_id and approval_status <> 'rejected' and id<>new.id) >=3 then
    raise exception 'Maximum 3 room photos';
  end if;
  if split_part(new.storage_path,'/',1)<>new.owner_id::text or split_part(new.storage_path,'/',2)<>new.hotel_id::text
    or not exists(select 1 from storage.objects o where o.bucket_id='hotel-images' and o.name=new.storage_path) then
    raise exception 'Room photo file is missing or outside owner folder';
  end if;
  new.is_cover := false;
  return new;
end $$;
revoke all on function private.guard_room_photo() from public,anon,authenticated;
create trigger guard_room_photo before insert or update on public.hotel_images
for each row execute function private.guard_room_photo();

-- Server-side booking safeguard: old rooms have no capacity metadata and
-- retain their historical flow; configured rooms cannot overbook capacity.
create or replace function private.guard_hotel_booking_item_capacity() returns trigger
language plpgsql security definer set search_path='' as $$
declare room public.hotel_rooms%rowtype;
begin
  select * into room from public.hotel_rooms where id=new.room_id;
  if not found or not room.active or room.archived_at is not null then raise exception 'Room unavailable'; end if;
  if room.max_adults is not null and (room.gst_included is distinct from true
      or new.guests < new.quantity or new.guests > new.quantity*(room.max_adults+room.max_children)) then
    raise exception 'Room guest capacity or tax-inclusive price is invalid';
  end if;
  return new;
end $$;
revoke all on function private.guard_hotel_booking_item_capacity() from public,anon,authenticated;
create trigger guard_hotel_booking_item_capacity before insert on public.hotel_booking_items
for each row execute function private.guard_hotel_booking_item_capacity();

-- No public bucket; policies apply to hotel-images once provisioned via Storage API.
-- Authorize exact owner/hotel path; public only approved referenced pictures.
create or replace function private.hotel_room_image_access(p_name text,p_op text) returns boolean
language plpgsql stable security definer set search_path='' as $$
declare uid uuid := auth.uid(); owner_segment text:=split_part(p_name,'/',1); hotel_segment text:=split_part(p_name,'/',2);
begin
  if p_op='select' then
    if exists(select 1 from public.hotel_images i join public.hotels h on h.id=i.hotel_id
      left join public.hotel_rooms r on r.id=i.room_id where i.storage_path=p_name and i.approval_status='approved' and h.approval_status='approved'
      and i.owner_id=h.owner_id and owner_segment=h.owner_id::text and hotel_segment=h.id::text
      and (i.room_id is null or (r.active and r.archived_at is null))) then return true; end if;
    if uid is not null and private.admin_has_permission('hotel_media_review') then return true; end if;
  end if;
  if uid is null or owner_segment<>uid::text or not exists(select 1 from public.hotels h where h.id::text=hotel_segment and h.owner_id=uid) then return false; end if;
  if p_op='select' then return true; end if;
  if p_op='insert' then return exists(select 1 from public.profiles p where p.id=uid and p.account_status='active'); end if;
  if p_op='delete' then return not exists(select 1 from public.hotel_images i where i.storage_path=p_name); end if;
  return false;
end $$;
revoke all on function private.hotel_room_image_access(text,text) from public,anon,authenticated;
grant execute on function private.hotel_room_image_access(text,text) to anon,authenticated;
create policy dsafar_hotel_image_read on storage.objects for select to anon,authenticated
using(bucket_id='hotel-images' and private.hotel_room_image_access(name,'select'));
create policy dsafar_hotel_image_upload on storage.objects for insert to authenticated
with check(bucket_id='hotel-images' and private.hotel_room_image_access(name,'insert'));
create policy dsafar_hotel_image_cleanup on storage.objects for delete to authenticated
using(bucket_id='hotel-images' and private.hotel_room_image_access(name,'delete'));
commit;

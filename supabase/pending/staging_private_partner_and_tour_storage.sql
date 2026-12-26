-- Supabase documents SQL bucket creation:
-- https://supabase.com/docs/guides/storage/buckets/creating-buckets
-- No objects are inserted, altered or deleted by this migration.
begin;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
 ('driver-documents','driver-documents',false,10485760,array['application/pdf','image/jpeg','image/png','image/webp']),
 ('hotel-documents','hotel-documents',false,10485760,array['application/pdf','image/jpeg','image/png','image/webp']),
 ('hotel-images','hotel-images',false,10485760,array['image/jpeg','image/png','image/webp']),
 ('tour-package-images','tour-package-images',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
-- If this migration is applied to a database with older conflicting buckets,
-- stop rather than silently expose documents or overwrite existing configuration.
do $$ begin
  if exists(select 1 from storage.buckets where id in ('driver-documents','hotel-documents','hotel-images','tour-package-images') and public)
  then raise exception 'Expected private buckets'; end if;
end $$;
create or replace function private.dsafar_partner_document_storage_access(p_bucket text,p_name text,p_op text)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare u uuid:=auth.uid(); parts text[]:=string_to_array(p_name,'/'); own boolean;
begin
  if u is null or p_name is null or p_op not in ('select','insert','delete') then return false; end if;
  own:=parts[1]=u::text;
  if p_bucket='driver-documents' then
    if cardinality(parts)<>2 or parts[2]='' then return false; end if;
    if p_op='select' then return own or private.admin_has_permission('driver_verification'); end if;
    if not own then return false; end if;
    if p_op='insert' then return exists(select 1 from public.driver_profiles d join public.profiles p on p.id=d.user_id where d.user_id=u and p.account_status='active'); end if;
    return not exists(select 1 from public.driver_documents d where d.storage_path=p_name);
  elsif p_bucket='hotel-documents' then
    if cardinality(parts)<>3 or parts[2]='' or parts[3]='' then return false; end if;
    own:=own and exists(select 1 from public.hotels h where h.id::text=parts[2] and h.owner_id=u);
    if p_op='select' then return own or private.admin_has_permission('hotel_verification'); end if;
    if not own then return false; end if;
    if p_op='insert' then return exists(select 1 from public.profiles p where p.id=u and p.account_status='active'); end if;
    return not exists(select 1 from public.hotel_documents d where d.storage_path=p_name);
  end if;
  return false;
end $$;
revoke all on function private.dsafar_partner_document_storage_access(text,text,text) from public,anon,authenticated;
grant execute on function private.dsafar_partner_document_storage_access(text,text,text) to authenticated;
create policy dsafar_partner_document_read on storage.objects for select to authenticated
using (bucket_id in ('driver-documents','hotel-documents') and private.dsafar_partner_document_storage_access(bucket_id,name,'select'));
create policy dsafar_partner_document_upload on storage.objects for insert to authenticated
with check (bucket_id in ('driver-documents','hotel-documents') and private.dsafar_partner_document_storage_access(bucket_id,name,'insert'));
create policy dsafar_partner_document_orphan_cleanup on storage.objects for delete to authenticated
using (bucket_id in ('driver-documents','hotel-documents') and private.dsafar_partner_document_storage_access(bucket_id,name,'delete'));
-- Hotel photos already have their own scoped approval/owner policies from the room migration.

create or replace function private.dsafar_tour_image_access(p_name text,p_op text)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare u uuid:=auth.uid(); parts text[]:=string_to_array(p_name,'/');
begin
  if cardinality(parts)<>2 or parts[2]='' then return false; end if;
  if p_op='select' and exists(select 1 from public.tour_packages t where t.image_path=p_name and t.active and t.approval_status='approved') then return true; end if;
  if u is null or not(private.admin_has_permission('booking_management') or private.admin_has_permission('tourism_management')) then return false; end if;
  if p_op='select' then return true; end if;
  if parts[1]<>u::text then return false; end if;
  if p_op='insert' then return true; end if;
  if p_op='delete' then return not exists(select 1 from public.tour_packages t where t.image_path=p_name); end if;
  return false;
end $$;
revoke all on function private.dsafar_tour_image_access(text,text) from public,anon,authenticated;
grant execute on function private.dsafar_tour_image_access(text,text) to anon,authenticated;
create policy dsafar_tour_image_read on storage.objects for select to anon,authenticated
using(bucket_id='tour-package-images' and private.dsafar_tour_image_access(name,'select'));
create policy dsafar_tour_image_upload on storage.objects for insert to authenticated
with check(bucket_id='tour-package-images' and private.dsafar_tour_image_access(name,'insert'));
create policy dsafar_tour_image_orphan_cleanup on storage.objects for delete to authenticated
using(bucket_id='tour-package-images' and private.dsafar_tour_image_access(name,'delete'));

-- Document metadata must point to an already uploaded private object, in the
-- exact authenticated owner's directory, and may not bind somebody else's file.
create or replace function private.guard_partner_document_storage_reference()
returns trigger language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); b text; expected text; parts text[];
begin
  if TG_TABLE_NAME='driver_documents' then
    b:='driver-documents'; expected:=new.driver_id::text;
  else
    b:='hotel-documents'; expected:=new.owner_id::text||'/'||new.hotel_id::text;
  end if;
  -- Comparisons are anchored by a slash, not an arbitrary prefix.
  parts:=string_to_array(new.storage_path,'/');
  if u is null or split_part(new.storage_path,'/',1)<>u::text or
     left(new.storage_path,length(expected)+1)<>expected||'/' or
     cardinality(parts)<>(case when b='driver-documents' then 2 else 3 end) or
     not exists(select 1 from storage.objects o where o.bucket_id=b and o.name=new.storage_path and o.owner_id=u::text) then
    raise exception 'Upload the matching document in your private folder first';
  end if;
  return new;
end $$;
revoke all on function private.guard_partner_document_storage_reference() from public,anon,authenticated;
create trigger trg_driver_document_real_storage before insert on public.driver_documents
for each row execute function private.guard_partner_document_storage_reference();
create trigger trg_hotel_document_real_storage before insert on public.hotel_documents
for each row execute function private.guard_partner_document_storage_reference();

-- Match the existing admin package permission set and require actual uploaded media.
create or replace function public.admin_set_tour_package_image(p_package_id uuid,p_image_path text)
returns public.tour_packages language plpgsql security definer set search_path='public','private','pg_temp' as $$
declare v_row public.tour_packages;
begin
 if auth.uid() is null or not(private.admin_has_permission('booking_management') or private.admin_has_permission('tourism_management')) then
   raise exception 'Tour package management permission required' using errcode='42501';
 end if;
 if p_image_path is null or length(p_image_path)>500 or split_part(p_image_path,'/',1)<>auth.uid()::text
  or not exists(select 1 from storage.objects o where o.bucket_id='tour-package-images' and o.name=p_image_path and o.owner_id=auth.uid()::text) then
   raise exception 'Upload a valid image into your private folder first';
 end if;
 update public.tour_packages set image_path=p_image_path where id=p_package_id returning * into v_row;
 if not found then raise exception 'Tour package not found'; end if;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'tour_package_image_updated','tour_package',p_package_id,jsonb_build_object('image_path',p_image_path));
 return v_row;
end $$;
commit;

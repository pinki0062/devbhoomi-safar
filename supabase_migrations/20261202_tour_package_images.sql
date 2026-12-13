-- Private Tour Package image storage, admin upload, and approved-customer read access.
alter table public.tour_packages add column if not exists image_path text;
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('tour-package-images','tour-package-images',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
create policy "Tour admins upload package images" on storage.objects for insert to authenticated
with check (bucket_id='tour-package-images' and (storage.foldername(name))[1]=auth.uid()::text and private.admin_has_permission('booking_management'));
create policy "Tour admins manage package images" on storage.objects for select to authenticated
using (bucket_id='tour-package-images' and private.admin_has_permission('booking_management'));
create policy "Customers read approved package images" on storage.objects for select to authenticated
using (bucket_id='tour-package-images' and exists (select 1 from public.tour_packages p where p.image_path=objects.name and p.active=true and p.approval_status='approved'));
create or replace function public.admin_set_tour_package_image(p_package_id uuid,p_image_path text)
returns public.tour_packages language plpgsql security definer set search_path=public,private as $$
declare v_row public.tour_packages;
begin
 if auth.uid() is null or not private.admin_has_permission('booking_management') then raise exception 'Not authorized to manage tour package images'; end if;
 if p_image_path is null or length(trim(p_image_path))=0 or length(p_image_path)>500 then raise exception 'Invalid tour package image path'; end if;
 if split_part(p_image_path,'/',1) <> auth.uid()::text then raise exception 'Image path must belong to the current admin'; end if;
 update public.tour_packages set image_path=p_image_path where id=p_package_id returning * into v_row;
 if not found then raise exception 'Tour package not found'; end if;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'tour_package_image_updated','tour_package',p_package_id,jsonb_build_object('image_path',p_image_path));
 return v_row;
end; $$;
revoke all on function public.admin_set_tour_package_image(uuid,text) from public,anon;
grant execute on function public.admin_set_tour_package_image(uuid,text) to authenticated;

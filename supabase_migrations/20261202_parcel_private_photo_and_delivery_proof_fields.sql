-- Private customer parcel photo storage and additive delivery proof metadata.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('parcel-private','parcel-private',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];

create policy "Customers upload own parcel photos" on storage.objects
for insert to authenticated
with check (bucket_id='parcel-private' and (storage.foldername(name))[1]=auth.uid()::text);

create policy "Customers read own parcel photos" on storage.objects
for select to authenticated
using (bucket_id='parcel-private' and ((storage.foldername(name))[1]=auth.uid()::text or private.admin_has_permission('booking_management')));

alter table public.parcel_bookings add column if not exists delivered_at timestamptz;
alter table public.parcel_bookings add column if not exists delivery_proof_path text;

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('driver-documents','driver-documents',false,10485760,array['application/pdf','image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false,file_size_limit=10485760,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Drivers upload own private documents" on storage.objects;
create policy "Drivers upload own private documents" on storage.objects for insert to authenticated
with check (bucket_id='driver-documents' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "Drivers read own private documents" on storage.objects;
create policy "Drivers read own private documents" on storage.objects for select to authenticated
using (bucket_id='driver-documents' and ((storage.foldername(name))[1]=(select auth.uid())::text or private.admin_has_permission('driver_verification')));
create or replace function public.admin_review_driver_document(p_document_id uuid,p_status text)
returns public.driver_documents language plpgsql security definer set search_path=public,private,pg_temp as $$
declare v_row public.driver_documents;
begin
 if not private.admin_has_permission('driver_verification') then raise exception 'Not authorized to review driver documents'; end if;
 if p_status not in ('approved','rejected') then raise exception 'Invalid document status'; end if;
 update public.driver_documents set review_status=p_status,reviewed_by=auth.uid() where id=p_document_id and review_status='pending' returning * into v_row;
 if v_row.id is null then raise exception 'Pending driver document not found'; end if;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'driver_document_'||p_status,'driver_document',v_row.id,jsonb_build_object('driver_id',v_row.driver_id,'document_type',v_row.document_type));
 return v_row;
end; $$;
revoke all on function public.admin_review_driver_document(uuid,text) from public,anon;
grant execute on function public.admin_review_driver_document(uuid,text) to authenticated;
create or replace function public.admin_list_pending_driver_documents()
returns table(id uuid,driver_id uuid,document_type text,storage_path text,review_status text,created_at timestamptz)
language sql stable security definer set search_path=public,private,pg_temp as $$
 select d.id,d.driver_id,d.document_type,d.storage_path,d.review_status,d.created_at from public.driver_documents d
 where d.review_status='pending' and private.admin_has_permission('driver_verification') order by d.created_at asc;
$$;
revoke all on function public.admin_list_pending_driver_documents() from public,anon;
grant execute on function public.admin_list_pending_driver_documents() to authenticated;

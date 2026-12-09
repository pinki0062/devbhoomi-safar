-- Devbhoomi Safar v353: persist on-device RC OCR suggestions for Admin review.
alter table public.driver_documents
  add column if not exists ocr_text text,
  add column if not exists ocr_registration_number text,
  add column if not exists ocr_passenger_capacity integer,
  add column if not exists ocr_engine text;

drop function if exists public.admin_list_pending_driver_documents();
create function public.admin_list_pending_driver_documents()
returns table(
  id uuid, driver_id uuid, document_type text, storage_path text,
  review_status text, created_at timestamptz,
  ocr_text text, ocr_registration_number text, ocr_passenger_capacity integer, ocr_engine text
)
language sql stable security definer
set search_path=public,private,pg_temp
as $$
  select d.id,d.driver_id,d.document_type,d.storage_path,d.review_status,d.created_at,
         d.ocr_text,d.ocr_registration_number,d.ocr_passenger_capacity,d.ocr_engine
  from public.driver_documents d
  where d.review_status='pending'
    and private.admin_has_permission('driver_verification')
  order by d.created_at asc;
$$;
revoke all on function public.admin_list_pending_driver_documents() from public,anon;
grant execute on function public.admin_list_pending_driver_documents() to authenticated;

#!/usr/bin/env python3
from pathlib import Path
import sys

root = Path(sys.argv[1])
backend = root / "src/services/backend.js"
source = backend.read_text()
old = """  const safeOcr = documentType === 'rc' && ocrData && !ocrData.error ? ocrData : null;
  const saved = await supabase.from('driver_documents').insert({ driver_id:user.id, document_type:documentType, storage_path:path, review_status:'pending', ocr_text:safeOcr?.rawText || null, ocr_registration_number:safeOcr?.registrationNumber || null, ocr_passenger_capacity:Number.isInteger(safeOcr?.passengerCapacity) ? safeOcr.passengerCapacity : null, ocr_engine:safeOcr?.engine || null }).select().single();
  if (saved.error) { await supabase.storage.from('driver-documents').remove([path]); throw saved.error; }
  return saved.data;
"""
new = """  const safeOcr = documentType === 'rc' && ocrData && !ocrData.error ? ocrData : null;
  const saved = await supabase.from('driver_documents').insert({
    driver_id:user.id, document_type:documentType, storage_path:path, review_status:'pending'
  }).select().single();
  if (saved.error) { await supabase.storage.from('driver-documents').remove([path]); throw saved.error; }
  if (safeOcr) {
    const metadata = await supabase.rpc('driver_save_rc_ocr_metadata', {
      p_document_id:saved.data.id,
      p_ocr_text:String(safeOcr.rawText || '').slice(0,20000),
      p_registration_number:safeOcr.registrationNumber || null,
      p_passenger_capacity:Number.isInteger(safeOcr.passengerCapacity) ? safeOcr.passengerCapacity : null
    });
    if (metadata.error) {
      await supabase.from('driver_documents').delete().eq('id', saved.data.id).eq('driver_id', user.id);
      await supabase.storage.from('driver-documents').remove([path]);
      throw metadata.error;
    }
  }
  return saved.data;
"""
if old not in source:
    raise SystemExit("Expected uploadMyDriverDocument OCR block not found; source not changed")
backend.write_text(source.replace(old, new, 1))

# Add the two already-reviewed SQL migrations to this source archive.
migrations = root / "supabase/migrations"
migrations.mkdir(parents=True, exist_ok=True)
files = {
"20261209180000_driver_rc_ocr_metadata_v353.sql": """-- Persist on-device RC OCR suggestions for Admin review.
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
""",
"20261209183000_driver_save_rc_ocr_metadata_v354.sql": """-- Driver may save only OCR suggestions for their own pending RC document.
create or replace function public.driver_save_rc_ocr_metadata(
  p_document_id uuid,
  p_ocr_text text,
  p_registration_number text,
  p_passenger_capacity integer
) returns void
language plpgsql security definer
set search_path=public,private,pg_temp
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then raise exception 'Authentication required'; end if;
  if p_ocr_text is null or length(p_ocr_text) > 20000 then raise exception 'OCR text is missing or too long'; end if;
  if p_registration_number is not null and length(p_registration_number) > 20 then raise exception 'Invalid registration number'; end if;
  if p_passenger_capacity is not null and (p_passenger_capacity < 1 or p_passenger_capacity > 100) then raise exception 'Invalid passenger capacity'; end if;
  update public.driver_documents
     set ocr_text=p_ocr_text,
         ocr_registration_number=nullif(upper(regexp_replace(coalesce(p_registration_number,''),'[^A-Z0-9]','','g')),''),
         ocr_passenger_capacity=p_passenger_capacity,
         ocr_engine='google_mlkit_on_device',
         review_status='pending'
   where id=p_document_id and driver_id=v_user and document_type='rc';
  if not found then raise exception 'RC document not found or not owned by current driver'; end if;
end;
$$;
revoke all on function public.driver_save_rc_ocr_metadata(uuid,text,text,integer) from public,anon;
grant execute on function public.driver_save_rc_ocr_metadata(uuid,text,text,integer) to authenticated;
"""
}
for name, sql in files.items():
    (migrations / name).write_text(sql)
print("Patched backend RPC integration and added v353/v354 SQL migrations.")

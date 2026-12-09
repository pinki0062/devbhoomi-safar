-- Driver may save only OCR suggestions for their own pending RC document.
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

create or replace function public.guard_driver_required_document_upload()
returns trigger
language plpgsql
security definer
set search_path to 'public','private','pg_temp'
as $function$
declare
  v_status text;
begin
  if new.document_type in ('license','rc','identity') then
    select verification_status into v_status
    from public.driver_profiles
    where user_id=new.driver_id
    for update;

    if v_status='approved' then
      update public.driver_profiles
      set verification_status='pending', online=false
      where user_id=new.driver_id;

      update public.vehicles set active=false where driver_id=new.driver_id;

      insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
      values(auth.uid(),'driver_auto_returned_to_pending','driver',new.driver_id,
        jsonb_build_object('reason','required_document_reuploaded',
          'document_type',new.document_type,'document_id',new.id));
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_guard_driver_required_document_upload on public.driver_documents;
create trigger trg_guard_driver_required_document_upload
after insert on public.driver_documents
for each row execute function public.guard_driver_required_document_upload();

create or replace function public.admin_set_driver_status(p_driver_id uuid, p_status text)
returns boolean
language plpgsql
security definer
set search_path to 'public', 'private', 'pg_temp'
as $function$
declare
  v_old_status text;
  v_missing text[] := array[]::text[];
  v_doc_type text;
  v_doc_status text;
begin
  if auth.uid() is null or not private.admin_has_permission('driver_verification') then
    raise exception 'Driver verification permission required';
  end if;
  if p_driver_id is null or p_status not in ('approved','rejected','suspended') then
    raise exception 'Invalid driver or status';
  end if;

  select verification_status into v_old_status
  from public.driver_profiles where user_id=p_driver_id for update;
  if not found then raise exception 'Driver profile not found'; end if;

  if p_status='approved' then
    foreach v_doc_type in array array['license','rc','identity'] loop
      select d.review_status into v_doc_status
      from public.driver_documents d
      where d.driver_id=p_driver_id and d.document_type=v_doc_type
      order by d.created_at desc, d.id desc
      limit 1;

      if v_doc_status is distinct from 'approved' then
        v_missing := array_append(v_missing, v_doc_type);
      end if;
    end loop;

    if not exists (select 1 from public.vehicles v
      where v.driver_id=p_driver_id and v.verification_status='approved') then
      v_missing := array_append(v_missing, 'approved_vehicle');
    end if;
    if cardinality(v_missing)>0 then
      raise exception 'Driver cannot be approved. Latest required documents/vehicle not approved: %', array_to_string(v_missing, ', ');
    end if;
  end if;

  update public.driver_profiles set verification_status=p_status, online=false
  where user_id=p_driver_id;
  update public.vehicles
  set active=(p_status='approved' and verification_status='approved')
  where driver_id=p_driver_id;

  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'driver_status_updated','driver',p_driver_id,
    jsonb_build_object('old_status',v_old_status,'new_status',p_status,
      'vehicle_activation_requires_vehicle_approval',true,
      'approval_requires_latest_documents',array['license','rc','identity'],
      'approval_requires_approved_vehicle',true));
  return true;
end;
$function$;

revoke all on function public.admin_set_driver_status(uuid,text) from public, anon;
grant execute on function public.admin_set_driver_status(uuid,text) to authenticated;
revoke all on function public.guard_driver_required_document_upload() from public, anon, authenticated;

-- Devbhoomi Safar v272: retire security-deposit approval gate.
-- Keeps historical ledger rows intact; disables new deposit collection.
-- Apply this migration to the linked Supabase project before release.

do $$
begin
  if to_regclass('public.partner_security_settings') is not null then
    execute 'update public.partner_security_settings set enabled=false where id=true';
  end if;
  if to_regclass('public.payment_gateway_settings') is not null then
    execute 'update public.payment_gateway_settings
             set collect_security_deposits=false,
                 driver_deposit_enabled=false,
                 hotel_owner_deposit_enabled=false,
                 vehicle_owner_deposit_enabled=false
             where id=true';
  end if;
end $$;

create or replace function public.admin_set_hotel_status(
  p_hotel_id uuid,
  p_status text,
  p_review_note text default null
)
returns boolean
language plpgsql
security definer
set search_path to public, private, pg_temp
as $function$
declare
  v_old_status text;
  v_owner_id uuid;
  v_note text := nullif(trim(p_review_note),'');
begin
  if auth.uid() is null or not private.admin_has_permission('hotel_verification') then
    raise exception 'Hotel verification permission required';
  end if;
  if p_hotel_id is null or p_status not in ('approved','rejected','suspended') then
    raise exception 'Invalid hotel or status';
  end if;
  if p_status='rejected' and v_note is null then
    raise exception 'Hotel rejection reason is required';
  end if;

  select approval_status, owner_id
    into v_old_status, v_owner_id
    from public.hotels
   where id=p_hotel_id
   for update;

  if not found then
    raise exception 'Hotel not found';
  end if;

  if p_status='approved' then
    if not exists (
      select 1 from public.hotel_documents d
       where d.hotel_id=p_hotel_id
         and d.owner_id=v_owner_id
         and d.review_status='approved'
    ) then
      raise exception 'Hotel approval requires at least one approved hotel document';
    end if;
    if not exists (
      select 1 from public.hotel_images i
       where i.hotel_id=p_hotel_id
         and i.owner_id=v_owner_id
         and i.approval_status='approved'
    ) then
      raise exception 'Hotel approval requires at least one approved hotel photo';
    end if;
    if not exists (
      select 1
        from public.hotel_rooms r
        join public.room_inventory ri on ri.room_id=r.id
       where r.hotel_id=p_hotel_id
         and r.active=true
         and ri.stay_date>=current_date
         and ri.available_count>0
    ) then
      raise exception 'Hotel approval requires an active room with future available inventory';
    end if;
  end if;

  update public.hotels
     set approval_status=p_status
   where id=p_hotel_id;

  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values (
    auth.uid(),
    'hotel_status_updated',
    'hotel',
    p_hotel_id,
    jsonb_build_object(
      'old_status',v_old_status,
      'new_status',p_status,
      'review_note',case when p_status='rejected' then v_note else null end,
      'security_deposit_required',false
    )
  );

  insert into public.notifications(user_id,title,body,entity_type,entity_id)
  values (
    v_owner_id,
    'Hotel application status updated | होटल आवेदन अपडेट',
    case when p_status='rejected'
      then 'आपके होटल आवेदन को अस्वीकार किया गया। कारण: '||v_note
      else 'आपके होटल आवेदन की स्थिति: '||p_status
    end,
    'hotel',
    p_hotel_id
  );

  return true;
end;
$function$;

grant execute on function public.admin_set_hotel_status(uuid,text,text) to authenticated;

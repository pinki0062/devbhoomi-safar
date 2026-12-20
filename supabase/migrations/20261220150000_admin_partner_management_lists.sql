-- Full partner management listings for existing Driver and Hotel records.
-- Existing profiles, driver_profiles, vehicles, documents and hotels are reused.
create or replace function public.admin_list_driver_management()
returns table (
  user_id uuid,
  full_name text,
  phone text,
  verification_status text,
  online boolean,
  selected_districts text[],
  created_at timestamptz,
  review_note text,
  vehicle_count bigint,
  approved_vehicle_count bigint,
  pending_document_count bigint
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('driver_verification') then
    raise exception 'Driver verification permission required' using errcode = '42501';
  end if;
  return query
    select d.user_id, coalesce(p.full_name,'—'), coalesce(p.phone,''),
           d.verification_status, d.online, d.selected_districts, d.created_at, d.review_note,
           (select count(*) from public.vehicles v where v.driver_id=d.user_id),
           (select count(*) from public.vehicles v where v.driver_id=d.user_id and v.active=true and v.verification_status='approved'),
           (select count(*) from public.driver_documents doc where doc.driver_id=d.user_id and doc.review_status='pending')
    from public.driver_profiles d
    left join public.profiles p on p.id=d.user_id
    order by case when d.verification_status='pending' then 0 when d.verification_status='approved' then 1 else 2 end,
             d.created_at desc;
end;
$$;

create or replace function public.admin_list_hotel_management()
returns table (
  hotel_id uuid,
  owner_id uuid,
  hotel_name text,
  category text,
  address text,
  approval_status text,
  owner_name text,
  owner_phone text,
  registration_number text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('hotel_verification') then
    raise exception 'Hotel verification permission required' using errcode = '42501';
  end if;
  return query
    select h.id,h.owner_id,h.name,h.category,h.address,h.approval_status,
           coalesce(h.owner_name,p.full_name,'—'),coalesce(h.owner_phone,p.phone,''),
           h.registration_number,h.created_at
    from public.hotels h
    left join public.profiles p on p.id=h.owner_id
    order by case when h.approval_status='pending' then 0 when h.approval_status='approved' then 1 else 2 end,
             h.created_at desc;
end;
$$;

revoke all on function public.admin_list_driver_management() from public, anon;
revoke all on function public.admin_list_hotel_management() from public, anon;
grant execute on function public.admin_list_driver_management() to authenticated;
grant execute on function public.admin_list_hotel_management() to authenticated;

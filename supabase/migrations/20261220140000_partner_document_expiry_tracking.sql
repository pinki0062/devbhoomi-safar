-- Add explicit expiry dates to existing partner document records.
-- No duplicate document tables are created.
alter table public.driver_documents add column if not exists expires_on date;
alter table public.driver_documents add column if not exists expiry_applicable boolean not null default false;
alter table public.hotel_documents add column if not exists expires_on date;
alter table public.hotel_documents add column if not exists expiry_applicable boolean not null default false;
alter table public.tour_operator_documents add column if not exists expires_on date;
alter table public.tour_operator_documents add column if not exists expiry_applicable boolean not null default false;

-- Keep the database invariant even if an authorized Admin updates the table
-- directly rather than calling the RPC.
do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.driver_documents'::regclass and conname='driver_documents_expiry_date_required') then
    alter table public.driver_documents add constraint driver_documents_expiry_date_required
      check (not expiry_applicable or expires_on is not null);
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.hotel_documents'::regclass and conname='hotel_documents_expiry_date_required') then
    alter table public.hotel_documents add constraint hotel_documents_expiry_date_required
      check (not expiry_applicable or expires_on is not null);
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.tour_operator_documents'::regclass and conname='tour_operator_documents_expiry_date_required') then
    alter table public.tour_operator_documents add constraint tour_operator_documents_expiry_date_required
      check (not expiry_applicable or expires_on is not null);
  end if;
end;
$$;

create index if not exists driver_documents_expiry_idx
  on public.driver_documents (expires_on) where expiry_applicable = true;
create index if not exists hotel_documents_expiry_idx
  on public.hotel_documents (expires_on) where expiry_applicable = true;
create index if not exists tour_operator_documents_expiry_idx
  on public.tour_operator_documents (expires_on) where expiry_applicable = true;

create or replace function public.admin_set_partner_document_expiry(
  p_partner_type text,
  p_document_id uuid,
  p_expiry_applicable boolean,
  p_expires_on date
)
returns void
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_partner_type text := lower(trim(coalesce(p_partner_type,'')));
  v_updated boolean := false;
begin
  if auth.uid() is null or p_document_id is null then
    raise exception 'Authenticated Admin and document ID required' using errcode = '42501';
  end if;
  if coalesce(p_expiry_applicable,false) and p_expires_on is null then
    raise exception 'Expiry date is required when expiry tracking is enabled' using errcode = '22023';
  end if;

  if v_partner_type = 'driver' then
    if not private.admin_has_permission('driver_verification') then
      raise exception 'Driver verification permission required' using errcode = '42501';
    end if;
    update public.driver_documents set expiry_applicable = coalesce(p_expiry_applicable,false), expires_on = case when coalesce(p_expiry_applicable,false) then p_expires_on else null end where id = p_document_id;
    v_updated := found;
  elsif v_partner_type = 'hotel_owner' then
    if not private.admin_has_permission('hotel_verification') then
      raise exception 'Hotel verification permission required' using errcode = '42501';
    end if;
    update public.hotel_documents set expiry_applicable = coalesce(p_expiry_applicable,false), expires_on = case when coalesce(p_expiry_applicable,false) then p_expires_on else null end where id = p_document_id;
    v_updated := found;
  elsif v_partner_type = 'tour_operator' then
    if not private.admin_has_permission('tour_operator_verification') then
      raise exception 'Tour Operator verification permission required' using errcode = '42501';
    end if;
    update public.tour_operator_documents set expiry_applicable = coalesce(p_expiry_applicable,false), expires_on = case when coalesce(p_expiry_applicable,false) then p_expires_on else null end where id = p_document_id;
    v_updated := found;
  else
    raise exception 'Invalid partner document type' using errcode = '22023';
  end if;

  if not v_updated then
    raise exception 'Partner document not found' using errcode = 'P0002';
  end if;

  insert into public.audit_logs (actor_id, action, target_type, target_id, metadata)
  values (auth.uid(), 'partner_document_expiry_updated', v_partner_type || '_document', p_document_id,
          jsonb_build_object('expiry_applicable',coalesce(p_expiry_applicable,false),'expires_on',case when coalesce(p_expiry_applicable,false) then p_expires_on else null end));
end;
$$;

create or replace function public.admin_list_partner_document_expiry_alerts(p_days integer default 30)
returns table (
  partner_type text,
  document_id uuid,
  owner_id uuid,
  partner_name text,
  document_type text,
  review_status text,
  expiry_applicable boolean,
  expires_on date,
  days_remaining integer,
  within_alert_window boolean
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_days integer := greatest(0,least(coalesce(p_days,30),365));
begin
  if auth.uid() is null or not (
    private.admin_has_permission('driver_verification')
    or private.admin_has_permission('hotel_verification')
    or private.admin_has_permission('tour_operator_verification')
  ) then
    raise exception 'Document verification permission required' using errcode = '42501';
  end if;

  return query
    select x.partner_type,x.document_id,x.owner_id,x.partner_name,x.document_type,x.review_status,
           x.expiry_applicable,x.expires_on,(x.expires_on - current_date)::integer,
           (x.expires_on is not null and x.expires_on <= current_date + v_days)
    from (
      select 'driver'::text as partner_type, d.id as document_id, d.driver_id as owner_id,
             coalesce(p.full_name,'Driver') as partner_name, d.document_type, d.review_status, d.expiry_applicable, d.expires_on
      from public.driver_documents d
      left join public.profiles p on p.id=d.driver_id
      where private.admin_has_permission('driver_verification')
        and d.document_type <> 'live_photo'
        and coalesce(d.review_status,'') <> 'rejected'
      union all
      select 'hotel_owner'::text, d.id, d.owner_id,
             coalesce(h.name,p.full_name,'Hotel Owner'), d.document_type, d.review_status, d.expiry_applicable, d.expires_on
      from public.hotel_documents d
      left join public.hotels h on h.id=d.hotel_id
      left join public.profiles p on p.id=d.owner_id
      where private.admin_has_permission('hotel_verification')
        and d.document_type <> 'live_photo'
        and coalesce(d.review_status,'') <> 'rejected'
      union all
      select 'tour_operator'::text, d.id, d.owner_id,
             coalesce(p.full_name,'Tour Operator'), d.document_type, d.review_status, d.expiry_applicable, d.expires_on
      from public.tour_operator_documents d
      left join public.profiles p on p.id=d.owner_id
      where private.admin_has_permission('tour_operator_verification')
        and coalesce(d.review_status,'') <> 'rejected'
    ) x
    order by x.expires_on asc, x.partner_type, x.partner_name;
end;
$$;

revoke all on function public.admin_set_partner_document_expiry(text,uuid,boolean,date) from public, anon;
revoke all on function public.admin_list_partner_document_expiry_alerts(integer) from public, anon;
grant execute on function public.admin_set_partner_document_expiry(text,uuid,boolean,date) to authenticated;
grant execute on function public.admin_list_partner_document_expiry_alerts(integer) to authenticated;

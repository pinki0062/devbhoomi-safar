-- Devbhoomi Safar: new refundable partner security-deposit foundation.
-- This is intentionally separate from retired legacy deposit RPCs and defaults OFF.
-- Do not apply to production until payment-provider webhook verification is implemented and tested.

begin;

create sequence if not exists public.partner_security_receipt_seq;

create table if not exists public.partner_security_deposit_settings (
  id boolean primary key default true check (id = true),
  driver_enabled boolean not null default false,
  driver_amount numeric(12,2) not null default 0 check (driver_amount >= 0),
  hotel_owner_enabled boolean not null default false,
  hotel_owner_amount numeric(12,2) not null default 0 check (hotel_owner_amount >= 0),
  terms_text text not null default 'यह Security Money Refundable है। Partner सेवा छोड़ने और आवश्यक समापन प्रक्रिया पूरी होने पर जमा Security Money वापस की जाएगी।',
  terms_version text not null default '1',
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);

insert into public.partner_security_deposit_settings(id)
values (true) on conflict (id) do nothing;

create table if not exists public.partner_security_deposit_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  partner_type text not null check (partner_type in ('driver','hotel_owner')),
  amount numeric(12,2) not null check (amount > 0),
  terms_text_snapshot text not null,
  terms_version text not null,
  declaration_accepted_at timestamptz not null,
  status text not null default 'awaiting_payment'
    check (status in ('awaiting_payment','paid','refund_requested','refunded','cancelled','payment_failed')),
  payment_provider text,
  provider_order_id text,
  provider_payment_id text unique,
  receipt_number text unique,
  paid_at timestamptz,
  refund_reference text,
  refunded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists partner_security_deposit_user_created_idx
  on public.partner_security_deposit_applications(user_id, created_at desc);
create index if not exists partner_security_deposit_status_created_idx
  on public.partner_security_deposit_applications(status, created_at desc);

alter table public.partner_security_deposit_settings enable row level security;
alter table public.partner_security_deposit_applications enable row level security;
revoke all on public.partner_security_deposit_settings from public, anon, authenticated;
revoke all on public.partner_security_deposit_applications from public, anon, authenticated;
revoke all on sequence public.partner_security_receipt_seq from public, anon, authenticated;

create or replace function public.get_partner_security_deposit_settings()
returns table(driver_enabled boolean, driver_amount numeric, hotel_owner_enabled boolean, hotel_owner_amount numeric, terms_text text, terms_version text)
language sql stable security definer set search_path = public, pg_temp
as $$
  select s.driver_enabled, s.driver_amount, s.hotel_owner_enabled, s.hotel_owner_amount, s.terms_text, s.terms_version
  from public.partner_security_deposit_settings s where s.id = true;
$$;

create or replace function public.admin_save_partner_security_deposit_settings(
  p_driver_enabled boolean,
  p_driver_amount numeric,
  p_hotel_owner_enabled boolean,
  p_hotel_owner_amount numeric,
  p_terms_text text,
  p_terms_version text
)
returns boolean
language plpgsql security definer set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts a
    where a.user_id = auth.uid() and a.active = true and a.admin_level = 'owner'
  ) then
    raise exception 'Only active Admin Owner can manage refundable security deposits';
  end if;
  if p_driver_amount is null or p_hotel_owner_amount is null
     or p_driver_amount < 0 or p_hotel_owner_amount < 0
     or (coalesce(p_driver_enabled,false) and p_driver_amount <= 0)
     or (coalesce(p_hotel_owner_enabled,false) and p_hotel_owner_amount <= 0) then
    raise exception 'Enabled security deposit requires a positive amount';
  end if;
  if length(trim(coalesce(p_terms_text,''))) < 80 then
    raise exception 'Refund declaration must contain at least 80 characters';
  end if;
  if length(trim(coalesce(p_terms_version,''))) < 1 then
    raise exception 'Terms version is required';
  end if;

  update public.partner_security_deposit_settings
  set driver_enabled = coalesce(p_driver_enabled,false),
      driver_amount = p_driver_amount,
      hotel_owner_enabled = coalesce(p_hotel_owner_enabled,false),
      hotel_owner_amount = p_hotel_owner_amount,
      terms_text = trim(p_terms_text),
      terms_version = trim(p_terms_version),
      updated_by = auth.uid(),
      updated_at = now()
  where id = true;

  insert into public.audit_logs(actor_id, action, target_type, metadata)
  values (auth.uid(), 'partner_security_deposit_settings_updated', 'partner_security_deposit_settings',
    jsonb_build_object('driver_enabled',p_driver_enabled,'driver_amount',p_driver_amount,
      'hotel_owner_enabled',p_hotel_owner_enabled,'hotel_owner_amount',p_hotel_owner_amount,
      'terms_version',trim(p_terms_version)));
  return true;
end;
$$;

create or replace function public.create_my_partner_security_deposit_application(
  p_partner_type text,
  p_terms_version text
)
returns public.partner_security_deposit_applications
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_enabled boolean;
  v_amount numeric(12,2);
  v_terms text;
  v_version text;
  v_row public.partner_security_deposit_applications;
begin
  if v_user_id is null then raise exception 'Login required'; end if;
  if p_partner_type not in ('driver','hotel_owner') then raise exception 'Invalid partner type'; end if;

  if p_partner_type = 'driver' then
    if not exists (select 1 from public.driver_profiles d where d.user_id = v_user_id) then
      raise exception 'Complete Driver registration first';
    end if;
  else
    if not exists (select 1 from public.hotels h where h.owner_id = v_user_id) then
      raise exception 'Complete Hotel registration first';
    end if;
  end if;

  select case when p_partner_type='driver' then s.driver_enabled else s.hotel_owner_enabled end,
         case when p_partner_type='driver' then s.driver_amount else s.hotel_owner_amount end,
         s.terms_text, s.terms_version
    into v_enabled, v_amount, v_terms, v_version
    from public.partner_security_deposit_settings s where s.id=true;

  if not coalesce(v_enabled,false) then raise exception 'Security deposit is not required currently'; end if;
  if p_terms_version is distinct from v_version then raise exception 'Security declaration changed; review the latest terms'; end if;
  if v_amount <= 0 then raise exception 'Invalid security deposit amount'; end if;

  select * into v_row from public.partner_security_deposit_applications a
   where a.user_id=v_user_id and a.partner_type=p_partner_type
     and a.status in ('awaiting_payment','paid','refund_requested')
   order by a.created_at desc limit 1;
  if found then return v_row; end if;

  insert into public.partner_security_deposit_applications(
    user_id, partner_type, amount, terms_text_snapshot, terms_version, declaration_accepted_at
  ) values (v_user_id,p_partner_type,v_amount,v_terms,v_version,now())
  returning * into v_row;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(v_user_id,'partner_security_deposit_declaration_accepted','partner_security_deposit',v_row.id,
    jsonb_build_object('partner_type',p_partner_type,'amount',v_amount,'terms_version',v_version));
  return v_row;
end;
$$;

create or replace function public.get_my_partner_security_deposit_applications()
returns setof public.partner_security_deposit_applications
language sql stable security definer set search_path = public, pg_temp
as $$
  select a.* from public.partner_security_deposit_applications a
  where a.user_id = auth.uid() order by a.created_at desc;
$$;

create or replace function public.admin_list_partner_security_deposit_applications(
  p_partner_type text default null,
  p_status text default null,
  p_limit integer default 100,
  p_offset integer default 0
)
returns table(id uuid,user_id uuid,partner_type text,amount numeric,status text,receipt_number text,
  paid_at timestamptz,refund_reference text,refunded_at timestamptz,created_at timestamptz,
  full_name text,phone text)
language plpgsql stable security definer set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('finance') then
    raise exception 'Finance permission required';
  end if;
  if p_partner_type is not null and p_partner_type not in ('driver','hotel_owner') then raise exception 'Invalid partner type'; end if;
  if p_limit < 1 or p_limit > 500 or p_offset < 0 then raise exception 'Invalid pagination'; end if;
  return query
  select a.id,a.user_id,a.partner_type,a.amount,a.status,a.receipt_number,a.paid_at,
         a.refund_reference,a.refunded_at,a.created_at,p.full_name,p.phone
  from public.partner_security_deposit_applications a
  left join public.profiles p on p.id=a.user_id
  where (p_partner_type is null or a.partner_type=p_partner_type)
    and (p_status is null or a.status=p_status)
  order by a.created_at desc limit p_limit offset p_offset;
end;
$$;

-- Only a verified server-side payment webhook using the service-role key may call this.
-- Client-side payment success callbacks cannot issue receipts.
create or replace function public.confirm_partner_security_deposit_payment(
  p_application_id uuid,
  p_payment_provider text,
  p_provider_order_id text,
  p_provider_payment_id text
)
returns public.partner_security_deposit_applications
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_row public.partner_security_deposit_applications;
begin
  if auth.role() <> 'service_role' then raise exception 'Verified payment webhook required'; end if;
  if p_application_id is null or length(trim(coalesce(p_payment_provider,''))) < 2
     or length(trim(coalesce(p_provider_payment_id,''))) < 4 then
    raise exception 'Verified payment identifiers are required';
  end if;
  update public.partner_security_deposit_applications
     set status='paid', payment_provider=trim(p_payment_provider),
         provider_order_id=nullif(trim(p_provider_order_id),''),
         provider_payment_id=trim(p_provider_payment_id),
         receipt_number='DS-SEC-'||to_char(now() at time zone 'Asia/Kolkata','YYYYMMDD')||'-'||lpad(nextval('public.partner_security_receipt_seq')::text,6,'0'),
         paid_at=now(), updated_at=now()
   where id=p_application_id and status='awaiting_payment'
   returning * into v_row;
  if not found then raise exception 'Application not found or payment already processed'; end if;

  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(v_row.user_id,'partner_security_deposit_paid','partner_security_deposit',v_row.id,
    jsonb_build_object('amount',v_row.amount,'receipt_number',v_row.receipt_number,
      'provider',v_row.payment_provider,'provider_payment_id',v_row.provider_payment_id));
  insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  values(v_row.user_id,'Security Money received | सिक्योरिटी मनी जमा',
    'आपकी Refundable Security Money ₹'||v_row.amount::text||' सफलतापूर्वक जमा हुई। Receipt: '||v_row.receipt_number,
    'partner_security_deposit',v_row.id,jsonb_build_object('receipt_number',v_row.receipt_number));
  return v_row;
end;
$$;

create or replace function public.admin_mark_partner_security_deposit_refunded(
  p_application_id uuid,
  p_refund_reference text
)
returns boolean
language plpgsql security definer set search_path = public, private, pg_temp
as $$
declare v_row public.partner_security_deposit_applications;
begin
  if auth.uid() is null or not private.admin_has_permission('finance') then raise exception 'Finance permission required'; end if;
  if length(trim(coalesce(p_refund_reference,''))) < 3 then raise exception 'Refund reference is required'; end if;
  update public.partner_security_deposit_applications
     set status='refunded',refund_reference=trim(p_refund_reference),refunded_at=now(),updated_at=now()
   where id=p_application_id and status='refund_requested'
   returning * into v_row;
  if not found then raise exception 'Refund request not found'; end if;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'partner_security_deposit_refunded','partner_security_deposit',v_row.id,
    jsonb_build_object('amount',v_row.amount,'refund_reference',trim(p_refund_reference)));
  insert into public.notifications(user_id,title,body,entity_type,entity_id)
  values(v_row.user_id,'Security Money refunded | सिक्योरिटी मनी वापस',
    'आपकी Security Money ₹'||v_row.amount::text||' वापस की गई। Reference: '||trim(p_refund_reference),
    'partner_security_deposit',v_row.id);
  return true;
end;
$$;

revoke all on function public.get_partner_security_deposit_settings() from public, anon;
revoke all on function public.admin_save_partner_security_deposit_settings(boolean,numeric,boolean,numeric,text,text) from public, anon;
revoke all on function public.create_my_partner_security_deposit_application(text,text) from public, anon;
revoke all on function public.get_my_partner_security_deposit_applications() from public, anon;
revoke all on function public.admin_list_partner_security_deposit_applications(text,text,integer,integer) from public, anon;
revoke all on function public.confirm_partner_security_deposit_payment(uuid,text,text,text) from public, anon, authenticated;
revoke all on function public.admin_mark_partner_security_deposit_refunded(uuid,text) from public, anon;
grant execute on function public.get_partner_security_deposit_settings() to authenticated;
grant execute on function public.admin_save_partner_security_deposit_settings(boolean,numeric,boolean,numeric,text,text) to authenticated;
grant execute on function public.create_my_partner_security_deposit_application(text,text) to authenticated;
grant execute on function public.get_my_partner_security_deposit_applications() to authenticated;
grant execute on function public.admin_list_partner_security_deposit_applications(text,text,integer,integer) to authenticated;
grant execute on function public.confirm_partner_security_deposit_payment(uuid,text,text,text) to service_role;
grant execute on function public.admin_mark_partner_security_deposit_refunded(uuid,text) to authenticated;

commit;

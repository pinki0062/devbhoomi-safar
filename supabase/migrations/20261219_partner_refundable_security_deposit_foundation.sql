-- Devbhoomi Safar: refundable Driver / Hotel Owner security deposits.
-- This migration is intentionally additive. It does not reactivate the retired
-- payment gateway flags or alter existing approval gates. Online collection stays
-- unavailable until a signed provider webhook / server-side verifier is deployed.

begin;

create table if not exists public.partner_security_deposit_settings (
  id boolean primary key default true check (id = true),
  driver_enabled boolean not null default false,
  driver_amount numeric(12,2) not null default 0 check (driver_amount >= 0),
  hotel_owner_enabled boolean not null default false,
  hotel_owner_amount numeric(12,2) not null default 0 check (hotel_owner_amount >= 0),
  declaration_text text not null default
    'यह Security Money refundable है। पार्टनरशिप समाप्त करने और सभी लंबित देनदारियों/जिम्मेदारियों का निपटारा होने के बाद, लागू शर्तों के अनुसार जमा राशि वापस की जाएगी। किसी वैध बकाया/क्षति/दायित्व की कटौती का विवरण लिखित में दिया जाएगा।',
  declaration_version integer not null default 1 check (declaration_version > 0),
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);
insert into public.partner_security_deposit_settings(id) values (true)
on conflict (id) do nothing;

create table if not exists public.partner_security_deposit_payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  partner_type text not null check (partner_type in ('driver','hotel_owner')),
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'INR' check (currency = 'INR'),
  status text not null default 'pending'
    check (status in ('pending','paid','failed','refund_pending','refunded','refund_failed')),
  declaration_version integer not null,
  declaration_text_snapshot text not null,
  declaration_accepted_at timestamptz not null,
  provider text,
  provider_order_id text,
  provider_payment_id text,
  receipt_number text unique,
  verified_at timestamptz,
  refund_status text not null default 'not_applicable'
    check (refund_status in ('not_applicable','pending','processed','failed')),
  refunded_at timestamptz,
  refund_reference text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(provider, provider_payment_id)
);
create index if not exists partner_security_deposit_payments_user_idx
  on public.partner_security_deposit_payments(user_id, created_at desc);
create index if not exists partner_security_deposit_payments_status_idx
  on public.partner_security_deposit_payments(status, created_at desc);

alter table public.partner_security_deposit_settings enable row level security;
alter table public.partner_security_deposit_payments enable row level security;
revoke all on public.partner_security_deposit_settings from anon, authenticated;
revoke all on public.partner_security_deposit_payments from anon, authenticated;

create or replace function public.get_partner_security_deposit_settings()
returns table (
  driver_enabled boolean, driver_amount numeric,
  hotel_owner_enabled boolean, hotel_owner_amount numeric,
  declaration_text text, declaration_version integer
)
language sql stable security definer
set search_path = public, pg_temp
as $$
  select s.driver_enabled, s.driver_amount,
         s.hotel_owner_enabled, s.hotel_owner_amount,
         s.declaration_text, s.declaration_version
    from public.partner_security_deposit_settings s
   where s.id = true;
$$;

create or replace function public.admin_set_partner_security_deposit_settings(
  p_driver_enabled boolean,
  p_driver_amount numeric,
  p_hotel_owner_enabled boolean,
  p_hotel_owner_amount numeric,
  p_declaration_text text
)
returns boolean
language plpgsql security definer
set search_path = public, private, pg_temp
as $$
declare
  v_version integer;
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts a
     where a.user_id = auth.uid() and a.active = true and a.admin_level = 'owner'
  ) then
    raise exception 'Only active Admin Owner can change Security Money settings';
  end if;
  if p_driver_amount is null or p_driver_amount < 0
     or p_hotel_owner_amount is null or p_hotel_owner_amount < 0 then
    raise exception 'Security Money amount cannot be negative';
  end if;
  if coalesce(p_driver_enabled,false) and p_driver_amount <= 0 then
    raise exception 'Driver Security Money must be greater than zero when enabled';
  end if;
  if coalesce(p_hotel_owner_enabled,false) and p_hotel_owner_amount <= 0 then
    raise exception 'Hotel Owner Security Money must be greater than zero when enabled';
  end if;
  if length(trim(coalesce(p_declaration_text,''))) < 80 then
    raise exception 'Refund declaration must clearly describe refund conditions';
  end if;

  update public.partner_security_deposit_settings
     set driver_enabled = coalesce(p_driver_enabled,false),
         driver_amount = p_driver_amount,
         hotel_owner_enabled = coalesce(p_hotel_owner_enabled,false),
         hotel_owner_amount = p_hotel_owner_amount,
         declaration_text = trim(p_declaration_text),
         declaration_version = declaration_version + 1,
         updated_by = auth.uid(),
         updated_at = now()
   where id = true
   returning declaration_version into v_version;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values (
    auth.uid(), 'partner_security_deposit_settings_updated',
    'partner_security_deposit_settings', null,
    jsonb_build_object(
      'driver_enabled', p_driver_enabled,
      'driver_amount', p_driver_amount,
      'hotel_owner_enabled', p_hotel_owner_enabled,
      'hotel_owner_amount', p_hotel_owner_amount,
      'declaration_version', v_version
    )
  );
  return true;
end;
$$;

-- The app may create a pending request only after explicit declaration acceptance.
-- A pending request is NOT proof of payment and cannot satisfy registration.
create or replace function public.create_my_partner_security_deposit_request(
  p_partner_type text,
  p_accept_declaration boolean
)
returns public.partner_security_deposit_payments
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_settings public.partner_security_deposit_settings%rowtype;
  v_payment public.partner_security_deposit_payments%rowtype;
  v_amount numeric(12,2);
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_partner_type not in ('driver','hotel_owner') then raise exception 'Invalid partner type'; end if;
  if p_accept_declaration is distinct from true then raise exception 'Refund declaration acceptance is required'; end if;

  select * into v_settings from public.partner_security_deposit_settings where id = true;
  if not found then raise exception 'Security Money settings unavailable'; end if;
  if p_partner_type = 'driver' then
    if not v_settings.driver_enabled then raise exception 'Driver Security Money is currently OFF'; end if;
    v_amount := v_settings.driver_amount;
  else
    if not v_settings.hotel_owner_enabled then raise exception 'Hotel Owner Security Money is currently OFF'; end if;
    v_amount := v_settings.hotel_owner_amount;
  end if;
  if v_amount <= 0 then raise exception 'Security Money amount is not configured'; end if;

  insert into public.partner_security_deposit_payments(
    user_id, partner_type, amount, declaration_version,
    declaration_text_snapshot, declaration_accepted_at
  ) values (
    auth.uid(), p_partner_type, v_amount, v_settings.declaration_version,
    v_settings.declaration_text, now()
  ) returning * into v_payment;
  return v_payment;
end;
$$;

-- Called only by a trusted server-side payment verifier after validating the
-- provider signature and matching the amount/order/user. Never call from mobile.
create or replace function public.service_confirm_partner_security_deposit_payment(
  p_payment_id uuid,
  p_provider text,
  p_provider_order_id text,
  p_provider_payment_id text,
  p_verified_metadata jsonb default '{}'::jsonb
)
returns text
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_payment public.partner_security_deposit_payments%rowtype;
  v_receipt text;
begin
  if coalesce(auth.role(),'') <> 'service_role' then
    raise exception 'Trusted payment verifier required';
  end if;
  if p_payment_id is null or nullif(trim(p_provider_payment_id),'') is null
     or nullif(trim(p_provider_order_id),'') is null
     or p_provider not in ('razorpay','cashfree','paytm','other') then
    raise exception 'Verified provider payment details are required';
  end if;

  select * into v_payment
    from public.partner_security_deposit_payments
   where id = p_payment_id
   for update;
  if not found then raise exception 'Security Money request not found'; end if;
  if v_payment.status = 'paid' then return v_payment.receipt_number; end if;
  if v_payment.status <> 'pending' then raise exception 'Payment request is not pending'; end if;

  v_receipt := 'DS-SD-' || to_char(now() at time zone 'UTC','YYYYMMDD') || '-' ||
               upper(substr(replace(p_payment_id::text,'-',''),1,10));

  update public.partner_security_deposit_payments
     set status = 'paid', provider = p_provider,
         provider_order_id = p_provider_order_id,
         provider_payment_id = p_provider_payment_id,
         receipt_number = v_receipt,
         verified_at = now(),
         metadata = coalesce(p_verified_metadata,'{}'::jsonb),
         updated_at = now()
   where id = p_payment_id;

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values (
    v_payment.user_id, 'partner_security_deposit_payment_verified',
    'partner_security_deposit_payment', p_payment_id,
    jsonb_build_object('partner_type',v_payment.partner_type,
      'amount',v_payment.amount,'receipt_number',v_receipt,'provider',p_provider)
  );
  insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  values (
    v_payment.user_id,
    'Security Money received | सिक्योरिटी मनी जमा',
    'आपकी ₹' || v_payment.amount::text || ' Security Money जमा होने की पुष्टि हो गई है। Receipt: ' || v_receipt,
    'partner_security_deposit_payment', p_payment_id,
    jsonb_build_object('receipt_number',v_receipt,'partner_type',v_payment.partner_type)
  );
  return v_receipt;
end;
$$;

create or replace function public.get_my_partner_security_deposit_payments()
returns setof public.partner_security_deposit_payments
language sql stable security definer
set search_path = public, pg_temp
as $$
  select p.* from public.partner_security_deposit_payments p
   where p.user_id = auth.uid()
   order by p.created_at desc;
$$;

revoke all on function public.get_partner_security_deposit_settings() from public, anon;
revoke all on function public.admin_set_partner_security_deposit_settings(boolean,numeric,boolean,numeric,text) from public, anon;
revoke all on function public.create_my_partner_security_deposit_request(text,boolean) from public, anon;
revoke all on function public.service_confirm_partner_security_deposit_payment(uuid,text,text,text,jsonb) from public, anon, authenticated;
revoke all on function public.get_my_partner_security_deposit_payments() from public, anon;
grant execute on function public.get_partner_security_deposit_settings() to authenticated;
grant execute on function public.admin_set_partner_security_deposit_settings(boolean,numeric,boolean,numeric,text) to authenticated;
grant execute on function public.create_my_partner_security_deposit_request(text,boolean) to authenticated;
grant execute on function public.service_confirm_partner_security_deposit_payment(uuid,text,text,text,jsonb) to service_role;
grant execute on function public.get_my_partner_security_deposit_payments() to authenticated;

commit;

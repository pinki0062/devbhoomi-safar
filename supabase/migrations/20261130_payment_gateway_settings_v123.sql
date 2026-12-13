create table if not exists public.payment_gateway_settings (
  id boolean primary key default true check (id = true),
  provider text not null default 'none' check (provider in ('none','razorpay','cashfree','paytm','other')),
  environment text not null default 'test' check (environment in ('test','live')),
  connection_status text not null default 'not_connected' check (connection_status in ('not_connected','configured','disabled')),
  merchant_id text, key_id text,
  collect_security_deposits boolean not null default false,
  driver_deposit_enabled boolean not null default true,
  hotel_owner_deposit_enabled boolean not null default true,
  vehicle_owner_deposit_enabled boolean not null default true,
  secret_configured boolean not null default false,
  webhook_configured boolean not null default false,
  notes text, updated_by uuid references auth.users(id), updated_at timestamptz not null default now()
);
insert into public.payment_gateway_settings(id) values(true) on conflict(id) do nothing;

create table if not exists public.payment_transactions (
  id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id),
  partner_type text check (partner_type in ('driver','hotel_owner','vehicle_owner')),
  purpose text not null check (purpose in ('booking','security_deposit','refund','other')),
  provider text not null check (provider in ('razorpay','cashfree','paytm','other','manual')),
  provider_order_id text, provider_payment_id text, amount numeric(12,2) not null check (amount >= 0),
  currency text not null default 'INR' check (currency = 'INR'),
  status text not null default 'pending' check (status in ('pending','success','failed','cancelled','refund_pending','refunded')),
  refund_status text not null default 'not_applicable' check (refund_status in ('not_applicable','pending','processed','failed')),
  receipt_reference text, verified_at timestamptz, metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  constraint payment_transactions_provider_payment_unique unique(provider, provider_payment_id)
);
create index if not exists payment_transactions_created_at_idx on public.payment_transactions(created_at desc);
create index if not exists payment_transactions_user_created_idx on public.payment_transactions(user_id, created_at desc);
create index if not exists payment_transactions_status_idx on public.payment_transactions(status);

alter table public.payment_gateway_settings enable row level security;
alter table public.payment_transactions enable row level security;
revoke all on public.payment_gateway_settings from anon, authenticated;
revoke all on public.payment_transactions from anon, authenticated;

create or replace function public.admin_get_payment_gateway_settings()
returns table(provider text, environment text, connection_status text, merchant_id text, key_id text,
 collect_security_deposits boolean, driver_deposit_enabled boolean, hotel_owner_deposit_enabled boolean,
 vehicle_owner_deposit_enabled boolean, secret_configured boolean, webhook_configured boolean, notes text, updated_at timestamptz)
language plpgsql stable security definer set search_path = public, private, pg_temp as $$
begin
 if auth.uid() is null or not (exists(select 1 from public.admin_accounts a where a.user_id=auth.uid() and a.active=true and a.admin_level='owner') or private.admin_has_permission('finance')) then raise exception 'Finance permission required'; end if;
 return query select s.provider,s.environment,s.connection_status,s.merchant_id,s.key_id,s.collect_security_deposits,s.driver_deposit_enabled,s.hotel_owner_deposit_enabled,s.vehicle_owner_deposit_enabled,s.secret_configured,s.webhook_configured,s.notes,s.updated_at from public.payment_gateway_settings s where s.id=true;
end; $$;

create or replace function public.admin_save_payment_gateway_settings(
 p_provider text, p_environment text, p_connection_status text, p_merchant_id text, p_key_id text,
 p_collect_security_deposits boolean, p_driver_deposit_enabled boolean, p_hotel_owner_deposit_enabled boolean,
 p_vehicle_owner_deposit_enabled boolean, p_notes text
) returns boolean language plpgsql security definer set search_path = public, private, pg_temp as $$
begin
 if auth.uid() is null or not exists(select 1 from public.admin_accounts a where a.user_id=auth.uid() and a.active=true and a.admin_level='owner') then raise exception 'Only active Admin Owner can change Payment Gateway settings'; end if;
 if p_provider not in ('none','razorpay','cashfree','paytm','other') or p_environment not in ('test','live') or p_connection_status not in ('not_connected','disabled') then raise exception 'Invalid gateway settings. Live activation requires a verified server-side setup.'; end if;
 if p_collect_security_deposits and p_provider='none' then raise exception 'Gateway provider चुनने के बाद ही Security Deposit online collection enable करें'; end if;
 update public.payment_gateway_settings set provider=p_provider,environment=p_environment,
  connection_status=case when p_provider='none' then 'not_connected' else p_connection_status end,
  merchant_id=nullif(trim(p_merchant_id),''),key_id=nullif(trim(p_key_id),''),collect_security_deposits=p_collect_security_deposits,
  driver_deposit_enabled=p_driver_deposit_enabled,hotel_owner_deposit_enabled=p_hotel_owner_deposit_enabled,
  vehicle_owner_deposit_enabled=p_vehicle_owner_deposit_enabled,notes=nullif(trim(p_notes),''),
  secret_configured=false,webhook_configured=false,updated_by=auth.uid(),updated_at=now() where id=true;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'payment_gateway_settings_updated','payment_gateway_settings',null,
  jsonb_build_object('provider',p_provider,'environment',p_environment,'connection_status',p_connection_status,'collect_security_deposits',p_collect_security_deposits,
   'driver_deposit_enabled',p_driver_deposit_enabled,'hotel_owner_deposit_enabled',p_hotel_owner_deposit_enabled,'vehicle_owner_deposit_enabled',p_vehicle_owner_deposit_enabled));
 return true;
end; $$;

create or replace function public.admin_list_payment_transactions(p_limit integer default 100, p_offset integer default 0)
returns table(id uuid,user_id uuid,partner_type text,purpose text,provider text,provider_order_id text,provider_payment_id text,
 amount numeric,currency text,status text,refund_status text,receipt_reference text,verified_at timestamptz,created_at timestamptz)
language plpgsql stable security definer set search_path = public, private, pg_temp as $$
begin
 if auth.uid() is null or not (exists(select 1 from public.admin_accounts a where a.user_id=auth.uid() and a.active=true and a.admin_level='owner') or private.admin_has_permission('finance')) then raise exception 'Finance permission required'; end if;
 return query select t.id,t.user_id,t.partner_type,t.purpose,t.provider,t.provider_order_id,t.provider_payment_id,t.amount,t.currency,t.status,t.refund_status,t.receipt_reference,t.verified_at,t.created_at
 from public.payment_transactions t order by t.created_at desc limit greatest(1,least(coalesce(p_limit,100),500)) offset greatest(0,coalesce(p_offset,0));
end; $$;
revoke all on function public.admin_get_payment_gateway_settings() from public, anon;
revoke all on function public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text) from public, anon;
revoke all on function public.admin_list_payment_transactions(integer,integer) from public, anon;
grant execute on function public.admin_get_payment_gateway_settings() to authenticated;
grant execute on function public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text) to authenticated;
grant execute on function public.admin_list_payment_transactions(integer,integer) to authenticated;

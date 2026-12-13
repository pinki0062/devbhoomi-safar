-- v124: keep online deposit collection disabled until a trusted server-side
-- gateway secret + signed webhook integration is implemented and verified.
-- The mobile app must never be able to switch collection on by saving preferences.

create or replace function public.admin_save_payment_gateway_settings(
 p_provider text, p_environment text, p_connection_status text, p_merchant_id text, p_key_id text,
 p_collect_security_deposits boolean, p_driver_deposit_enabled boolean, p_hotel_owner_deposit_enabled boolean,
 p_vehicle_owner_deposit_enabled boolean, p_notes text
) returns boolean language plpgsql security definer set search_path = public, private, pg_temp as $$
begin
 if auth.uid() is null or not exists(select 1 from public.admin_accounts a where a.user_id=auth.uid() and a.active=true and a.admin_level='owner') then
  raise exception 'Only active Admin Owner can change Payment Gateway settings';
 end if;
 if p_provider not in ('none','razorpay','cashfree','paytm','other') or p_environment not in ('test','live') or p_connection_status not in ('not_connected','disabled') then
  raise exception 'Invalid gateway settings. Live activation requires a verified server-side setup.';
 end if;
 if coalesce(p_collect_security_deposits,false) then
  raise exception 'Online Security Deposit collection is locked until server-side gateway secrets and signed webhooks are implemented and verified';
 end if;
 update public.payment_gateway_settings set provider=p_provider,environment=p_environment,
  connection_status=case when p_provider='none' then 'not_connected' else p_connection_status end,
  merchant_id=nullif(trim(p_merchant_id),''),key_id=nullif(trim(p_key_id),''),collect_security_deposits=false,
  driver_deposit_enabled=p_driver_deposit_enabled,hotel_owner_deposit_enabled=p_hotel_owner_deposit_enabled,
  vehicle_owner_deposit_enabled=p_vehicle_owner_deposit_enabled,notes=nullif(trim(p_notes),''),
  secret_configured=false,webhook_configured=false,updated_by=auth.uid(),updated_at=now() where id=true;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'payment_gateway_settings_updated','payment_gateway_settings',null,
  jsonb_build_object('provider',p_provider,'environment',p_environment,'connection_status',p_connection_status,'collect_security_deposits',false,
   'driver_deposit_enabled',p_driver_deposit_enabled,'hotel_owner_deposit_enabled',p_hotel_owner_deposit_enabled,'vehicle_owner_deposit_enabled',p_vehicle_owner_deposit_enabled));
 return true;
end; $$;
revoke all on function public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text) from public, anon;
grant execute on function public.admin_save_payment_gateway_settings(text,text,text,text,text,boolean,boolean,boolean,boolean,text) to authenticated;

update public.payment_gateway_settings
set collect_security_deposits=false,
    connection_status='not_connected',
    secret_configured=false,
    webhook_configured=false
where id=true;

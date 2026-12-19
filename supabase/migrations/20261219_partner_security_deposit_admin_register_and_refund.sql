-- Admin register and manual refund reconciliation for refundable partner deposits.
-- A refund is marked processed only after an actual bank/gateway refund reference is supplied.
begin;

create or replace function public.admin_list_partner_security_deposit_payments(
  p_limit integer default 100,
  p_offset integer default 0
)
returns setof public.partner_security_deposit_payments
language plpgsql stable security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts a
     where a.user_id = auth.uid() and a.active = true
       and (a.admin_level = 'owner' or private.admin_has_permission('finance'))
  ) then
    raise exception 'Finance permission required';
  end if;
  return query
    select p.* from public.partner_security_deposit_payments p
     order by p.created_at desc
     limit greatest(1,least(coalesce(p_limit,100),500))
     offset greatest(0,coalesce(p_offset,0));
end;
$$;

create or replace function public.admin_mark_partner_security_deposit_refunded(
  p_payment_id uuid,
  p_refund_reference text
)
returns boolean
language plpgsql security definer
set search_path = public, private, pg_temp
as $$
declare
  v_payment public.partner_security_deposit_payments%rowtype;
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts a
     where a.user_id = auth.uid() and a.active = true and a.admin_level = 'owner'
  ) then
    raise exception 'Only active Admin Owner can reconcile Security Money refunds';
  end if;
  if p_payment_id is null or length(trim(coalesce(p_refund_reference,''))) < 5 then
    raise exception 'Valid refund transaction reference is required';
  end if;
  select * into v_payment from public.partner_security_deposit_payments
   where id = p_payment_id for update;
  if not found then raise exception 'Security Money payment not found'; end if;
  if v_payment.status not in ('paid','refund_pending') then
    raise exception 'Only a paid Security Money deposit can be refunded';
  end if;
  update public.partner_security_deposit_payments
     set status = 'refunded', refund_status = 'processed',
         refunded_at = now(), refund_reference = trim(p_refund_reference),
         updated_at = now()
   where id = p_payment_id;
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'partner_security_deposit_refund_reconciled',
    'partner_security_deposit_payment',p_payment_id,
    jsonb_build_object('user_id',v_payment.user_id,'partner_type',v_payment.partner_type,
      'amount',v_payment.amount,'refund_reference',trim(p_refund_reference)));
  insert into public.notifications(user_id,title,body,entity_type,entity_id,metadata)
  values(v_payment.user_id,'Security Money refund recorded | सिक्योरिटी मनी वापसी दर्ज',
    '₹'||v_payment.amount::text||' Security Money की वापसी दर्ज की गई है। Reference: '||trim(p_refund_reference),
    'partner_security_deposit_payment',p_payment_id,
    jsonb_build_object('refund_reference',trim(p_refund_reference),'amount',v_payment.amount));
  return true;
end;
$$;

revoke all on function public.admin_list_partner_security_deposit_payments(integer,integer) from public,anon;
revoke all on function public.admin_mark_partner_security_deposit_refunded(uuid,text) from public,anon;
grant execute on function public.admin_list_partner_security_deposit_payments(integer,integer) to authenticated;
grant execute on function public.admin_mark_partner_security_deposit_refunded(uuid,text) to authenticated;

commit;

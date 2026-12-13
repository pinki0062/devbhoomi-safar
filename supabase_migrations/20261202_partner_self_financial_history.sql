create or replace function public.get_my_partner_financial_history(p_limit integer default 100)
returns jsonb
language plpgsql
security definer
set search_path=public,private,pg_temp
as $$
declare v_uid uuid := auth.uid();
declare v_role text;
declare v_result jsonb;
begin
 if v_uid is null then raise exception 'Authentication required'; end if;
 select ur.role into v_role from public.user_roles ur where ur.user_id=v_uid
 and ur.role in ('driver','hotel_owner') order by case ur.role when 'driver' then 1 else 2 end limit 1;
 if v_role is null then raise exception 'Partner account required'; end if;
 select jsonb_build_object(
   'partner_type',v_role,
   'ledger',coalesce((select jsonb_agg(to_jsonb(x) order by x.created_at desc) from (
     select id,entry_type,amount,reference_type,reference_id,description,metadata,created_at
     from public.partner_financial_ledger where user_id=v_uid and partner_type=v_role
     order by created_at desc limit greatest(1,least(coalesce(p_limit,100),200))
   ) x),'[]'::jsonb),
   'payments',coalesce((select jsonb_agg(to_jsonb(y) order by y.created_at desc) from (
     select id,purpose,provider,amount,currency,status,refund_status,receipt_reference,verified_at,created_at
     from public.payment_transactions where user_id=v_uid and partner_type=v_role
     order by created_at desc limit greatest(1,least(coalesce(p_limit,100),200))
   ) y),'[]'::jsonb)
 ) into v_result;
 return v_result;
end;
$$;
revoke all on function public.get_my_partner_financial_history(integer) from public,anon;
grant execute on function public.get_my_partner_financial_history(integer) to authenticated;

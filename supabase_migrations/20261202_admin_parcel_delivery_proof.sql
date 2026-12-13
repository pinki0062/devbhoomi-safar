-- Applied to Supabase project azxlgjqxhncamdykdzjn.
-- Private parcel proof upload and audited admin delivery confirmation.
create policy "Parcel admins upload delivery proof" on storage.objects for insert to authenticated
with check (bucket_id='parcel-private' and (storage.foldername(name))[1]=auth.uid()::text and private.admin_has_permission('booking_management'));

create or replace function public.admin_mark_parcel_delivered(p_booking_id uuid,p_delivery_proof_path text)
returns public.parcel_bookings
language plpgsql security definer
set search_path=public,private,pg_temp
as $$
declare v_row public.parcel_bookings;
begin
 if auth.uid() is null or not private.admin_has_permission('booking_management') then raise exception 'Permission denied: booking_management'; end if;
 if p_delivery_proof_path is null or length(trim(p_delivery_proof_path))=0 or split_part(p_delivery_proof_path,'/',1) <> auth.uid()::text then raise exception 'Valid delivery proof is required'; end if;
 if not exists(select 1 from storage.objects o where o.bucket_id='parcel-private' and o.name=p_delivery_proof_path) then raise exception 'Delivery proof file not found'; end if;
 select * into v_row from public.parcel_bookings where id=p_booking_id for update;
 if not found then raise exception 'Parcel booking not found'; end if;
 if v_row.status <> 'in_transit' then raise exception 'Only in-transit parcels can be marked delivered'; end if;
 update public.parcel_bookings set status='delivered', delivered_at=now(), delivery_proof_path=p_delivery_proof_path where id=p_booking_id returning * into v_row;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata) values(auth.uid(),'parcel_delivery_confirmed','parcel_booking',v_row.id,jsonb_build_object('proof_path',p_delivery_proof_path,'delivered_at',v_row.delivered_at));
 return v_row;
end; $$;
revoke all on function public.admin_mark_parcel_delivered(uuid,text) from public,anon;
grant execute on function public.admin_mark_parcel_delivered(uuid,text) to authenticated;

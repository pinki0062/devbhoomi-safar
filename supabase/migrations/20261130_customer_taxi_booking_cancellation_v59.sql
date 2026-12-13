create or replace function public.customer_cancel_taxi_booking(p_booking_id uuid)
returns boolean
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $function$
declare v_booking public.bookings%rowtype;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  select * into v_booking
  from public.bookings
  where id=p_booking_id and customer_id=auth.uid()
  for update;
  if not found then raise exception 'Booking not found'; end if;
  if v_booking.status <> 'pending' or v_booking.driver_id is not null then
    raise exception 'Driver assign होने के बाद Customer ऐप से सीधे Cancel नहीं कर सकता। Support से संपर्क करें।';
  end if;
  update public.bookings set status='cancelled' where id=p_booking_id;
  insert into public.booking_events(booking_id,actor_id,event_type,details)
  values(p_booking_id,auth.uid(),'cancelled',jsonb_build_object('cancelled_by','customer','previous_status',v_booking.status));
  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'customer_cancelled_taxi_booking','booking',p_booking_id,
    jsonb_build_object('previous_status',v_booking.status,'driver_assigned',false));
  return true;
end;
$function$;
revoke all on function public.customer_cancel_taxi_booking(uuid) from public,anon;
grant execute on function public.customer_cancel_taxi_booking(uuid) to authenticated;

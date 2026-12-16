create or replace function public.cancel_sharing_booking(p_booking_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  v_trip_id uuid; v_seats integer; v_departure timestamptz; v_trip_status text;
  v_booking_status text; v_advance_status text; v_advance_amount numeric;
  v_departed_at timestamptz; v_arrived_at timestamptz; v_release_seats boolean;
  v_refund_status text; v_refund_due numeric; v_fare_locked_at timestamptz;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  select b.trip_id into v_trip_id from public.shared_taxi_bookings b
  where b.id=p_booking_id and b.customer_id=auth.uid();
  if not found then raise exception 'Booking not found'; end if;

  select t.departure_at,t.status,t.driver_departed_at,t.driver_arrived_at,t.fare_locked_at
  into v_departure,v_trip_status,v_departed_at,v_arrived_at,v_fare_locked_at
  from public.shared_taxi_trips t where t.id=v_trip_id for update;
  if not found then raise exception 'Trip not found'; end if;

  -- Sharing cancellation closes at departure/fare cutoff. Never release seats after cutoff.
  if v_trip_status <> 'scheduled' or v_departure <= now() or v_fare_locked_at is not null
     or v_departed_at is not null or v_arrived_at is not null then
    raise exception 'Sharing booking cancellation cutoff has passed; contact support if this is an emergency';
  end if;

  select b.seats_booked,b.status,b.advance_payment_status,b.home_pickup_advance
  into v_seats,v_booking_status,v_advance_status,v_advance_amount
  from public.shared_taxi_bookings b
  where b.id=p_booking_id and b.customer_id=auth.uid() and b.status in('pending','confirmed')
  for update;
  if not found then raise exception 'Booking is already cancelled or not active'; end if;

  v_release_seats := true;
  v_refund_status := case
    when v_advance_amount>0 and v_advance_status in('paid_cash','paid_upi')
      and v_departure>=now()+interval '2 hours' then 'eligible'
    when v_advance_amount>0 and v_advance_status in('paid_cash','paid_upi') then 'non_refundable'
    else 'not_applicable' end;
  v_refund_due := case when v_refund_status='eligible' then v_advance_amount else 0 end;

  update public.shared_taxi_bookings set status='cancelled',
    advance_refund_status=v_refund_status,advance_refund_due=v_refund_due
  where id=p_booking_id and customer_id=auth.uid() and status in('pending','confirmed');
  if not found then raise exception 'Booking is already cancelled or not active'; end if;

  update public.shared_taxi_trips set available_seats=least(total_seats,available_seats+v_seats)
  where id=v_trip_id and status='scheduled' and departure_at>now() and fare_locked_at is null;

  insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
  values(auth.uid(),'sharing_booking_cancelled','shared_taxi_booking',p_booking_id,
    jsonb_build_object('trip_id',v_trip_id,'seats_released',v_seats,
      'prior_status',v_booking_status,'driver_departed_at',v_departed_at,'driver_arrived_at',v_arrived_at,
      'advance_payment_status',v_advance_status,'advance_refund_status',v_refund_status,
      'advance_refund_due',v_refund_due,'cancellation_cutoff',v_departure));
  return true;
end;
$function$;
revoke all on function public.cancel_sharing_booking(uuid) from public, anon;
grant execute on function public.cancel_sharing_booking(uuid) to authenticated;

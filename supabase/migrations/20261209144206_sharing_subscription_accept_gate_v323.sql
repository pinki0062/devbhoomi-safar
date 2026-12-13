-- Sharing booking acceptance is a new ride commitment and must respect subscription expiry.
create or replace function public.driver_review_sharing_booking(p_booking_id uuid,p_accept boolean)
returns boolean language plpgsql security definer set search_path=public,pg_temp
as $function$
declare
 v_trip_id uuid;
 v_seats integer;
 v_trip public.shared_taxi_trips%rowtype;
 v_customer uuid;
 v_sub public.driver_subscriptions%rowtype;
begin
 if auth.uid() is null then raise exception 'Login required'; end if;
 select b.trip_id into v_trip_id
 from public.shared_taxi_bookings b
 join public.shared_taxi_trips t on t.id=b.trip_id
 where b.id=p_booking_id and t.driver_id=auth.uid();
 if not found then raise exception 'Sharing request not found'; end if;
 select * into v_trip from public.shared_taxi_trips where id=v_trip_id for update;
 if v_trip.status<>'scheduled' or v_trip.fare_locked_at is not null
   or v_trip.fare_cutoff_at<=now() or v_trip.departure_at<=now() then
  raise exception 'Sharing booking cutoff has passed';
 end if;
 if not exists(select 1 from public.driver_profiles dp
   where dp.user_id=auth.uid() and dp.verification_status='approved' and dp.online=true) then
  raise exception 'Approved online driver is required to accept a Sharing passenger';
 end if;
 select * into v_sub from public.driver_subscriptions where driver_id=auth.uid() for update;
 if not found then
  raise exception 'Subscription record missing. Admin must activate the Driver trial or Driver must purchase a plan.';
 end if;
 if v_sub.exempt_by_admin is distinct from true
   and not (v_sub.status='trialing' and v_sub.trial_ends_at>now())
   and not (v_sub.status='active' and v_sub.current_period_end>now()) then
  raise exception 'Subscription expired or inactive. Renew to accept new Sharing passengers.';
 end if;
 if not exists(select 1 from public.vehicles v
   where v.id=v_trip.vehicle_id and v.driver_id=auth.uid()
    and v.active=true and v.verification_status='approved') then
  raise exception 'Trip vehicle is no longer active and Admin-approved';
 end if;
 select b.seats_booked,b.customer_id into v_seats,v_customer
 from public.shared_taxi_bookings b
 where b.id=p_booking_id and b.status='pending' for update;
 if not found then raise exception 'This request is no longer pending'; end if;
 if p_accept then
  update public.shared_taxi_bookings set status='confirmed'
   where id=p_booking_id and status='pending';
  insert into public.notifications(user_id,title,body,entity_type,entity_id)
  values(v_customer,'Sharing booking accepted | सीट बुकिंग स्वीकार',
   'Driver accepted your seats. Home Pickup, if requested, is awaiting a separate driver decision. | सीटें स्वीकार हैं; Home Pickup पर ड्राइवर का अलग निर्णय बाकी है।',
   'shared_taxi_booking',p_booking_id);
 else
  update public.shared_taxi_bookings set status='cancelled',
   home_pickup_status=case when pickup_option='home' then 'rejected' else home_pickup_status end,
   pickup_option='self',home_pickup_advance=0,advance_payment_status='not_required',
   home_pickup_charge=0,home_pickup_distance_km=0
  where id=p_booking_id and status='pending';
  update public.shared_taxi_trips set available_seats=least(total_seats,available_seats+v_seats)
   where id=v_trip_id;
  insert into public.notifications(user_id,title,body,entity_type,entity_id)
  values(v_customer,'Sharing request declined | सीट बुकिंग अस्वीकार',
   'Driver declined your sharing booking. | ड्राइवर ने सीट बुकिंग अस्वीकार की है।',
   'shared_taxi_booking',p_booking_id);
 end if;
 insert into public.audit_logs(actor_id,action,target_type,target_id,metadata)
 values(auth.uid(),case when p_accept then 'sharing_booking_accepted' else 'sharing_booking_declined' end,
  'shared_taxi_booking',p_booking_id,jsonb_build_object('trip_id',v_trip_id,'customer_id',v_customer,'seats',v_seats,
   'subscription_status',v_sub.status,'subscription_exempt',v_sub.exempt_by_admin));
 return true;
end;
$function$;
revoke all on function public.driver_review_sharing_booking(uuid,boolean) from public,anon;
grant execute on function public.driver_review_sharing_booking(uuid,boolean) to authenticated;
notify pgrst,'reload schema';

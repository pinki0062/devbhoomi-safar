-- Admin-only OTP operational report. Never expose OTP plaintext or hashes.
create or replace function public.admin_list_otp_verification_report(
  p_limit integer default 200,
  p_offset integer default 0
)
returns table (
  otp_type text,
  reference_id uuid,
  challenge_type text,
  customer_id uuid,
  responsible_user_id uuid,
  generated_at timestamptz,
  expires_at timestamptz,
  attempts integer,
  verified_at timestamptz,
  verification_status text
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $function$
begin
  if auth.uid() is null or not private.admin_has_permission('reports') then
    raise exception 'Reports permission required';
  end if;
  if p_limit is null or p_limit < 1 or p_limit > 500
     or p_offset is null or p_offset < 0 then
    raise exception 'Invalid pagination';
  end if;

  return query
  select q.otp_type, q.reference_id, q.challenge_type, q.customer_id,
         q.responsible_user_id, q.generated_at, q.expires_at, q.attempts,
         q.verified_at,
         case
           when q.verified_at is not null then 'verified'
           when q.expires_at <= now() then 'expired'
           else 'pending'
         end::text
  from (
    select 'taxi_ride_start'::text as otp_type,
           t.booking_id as reference_id, null::text as challenge_type,
           t.customer_id, t.driver_id as responsible_user_id,
           t.last_sent_at as generated_at, t.expires_at, t.attempts,
           t.verified_at, t.created_at as sort_created_at
    from public.taxi_ride_start_otps t
    union all
    select 'hotel_checkin'::text,
           h.booking_group_id, null::text,
           h.customer_id, h.hotel_owner_id,
           h.last_generated_at, h.expires_at, h.attempts,
           h.verified_at, h.created_at
    from public.hotel_checkin_otp_challenges h
    union all
    select 'parcel'::text,
           p.parcel_booking_id, p.challenge_type,
           null::uuid, p.driver_id,
           p.last_sent_at, p.expires_at, p.attempts,
           p.verified_at, p.created_at
    from public.parcel_otp_challenges p
  ) q
  order by q.sort_created_at desc
  limit p_limit offset p_offset;
end;
$function$;

revoke all on function public.admin_list_otp_verification_report(integer, integer) from public;
revoke all on function public.admin_list_otp_verification_report(integer, integer) from anon;
grant execute on function public.admin_list_otp_verification_report(integer, integer) to authenticated;

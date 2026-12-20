-- Safe Admin parcel OTP tracking: expose metadata only, never OTP hashes or codes.
create or replace function public.admin_list_parcel_otp_status()
returns table (
  parcel_booking_id uuid,
  challenge_type text,
  driver_id uuid,
  attempts integer,
  expires_at timestamptz,
  verified_at timestamptz,
  created_at timestamptz,
  is_expired boolean,
  is_verified boolean
)
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
begin
  if auth.uid() is null or not private.admin_has_permission('booking_management') then
    raise exception 'Booking management permission required' using errcode = '42501';
  end if;
  return query
    select c.parcel_booking_id, c.challenge_type, c.driver_id, c.attempts,
           c.expires_at, c.verified_at, c.created_at,
           (c.verified_at is null and c.expires_at <= now()),
           (c.verified_at is not null)
    from public.parcel_otp_challenges c
    order by c.created_at desc
    limit 500;
end;
$$;

revoke all on function public.admin_list_parcel_otp_status() from public, anon;
grant execute on function public.admin_list_parcel_otp_status() to authenticated;

-- Rollback for 20261220161000_admin_dashboard_complete_metrics.sql
-- Restores the previous dashboard RPC definition from
-- 20261220100100_admin_dashboard_live_metrics.sql.
-- No table or business data is modified.

create or replace function public.admin_get_dashboard_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_day_start timestamptz := date_trunc('day', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata';
  v_day_end timestamptz := (date_trunc('day', now() at time zone 'Asia/Kolkata') + interval '1 day') at time zone 'Asia/Kolkata';
  v_booking_access boolean := private.admin_has_permission('booking_management');
  v_driver_access boolean := private.admin_has_permission('driver_verification');
  v_hotel_access boolean := private.admin_has_permission('hotel_verification');
  v_complaint_access boolean := private.admin_has_permission('complaints');
  v_finance_access boolean := private.admin_has_permission('finance');
  v_result jsonb;
begin
  if auth.uid() is null or not exists (
    select 1 from public.admin_accounts aa
    where aa.user_id = auth.uid() and aa.active = true
  ) then
    raise exception 'Active Admin access required' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'generated_at', now(),
    'timezone', 'Asia/Kolkata',
    'booking_metrics', case when v_booking_access then (
      select jsonb_build_object(
        'total', count(*),
        'today', count(*) filter (where b.created_at >= v_day_start and b.created_at < v_day_end),
        'cancelled', count(*) filter (where b.status = 'cancelled'),
        'stuck_pending_over_15m', count(*) filter (
          where b.status = 'pending' and b.created_at < now() - interval '15 minutes'
        )
      ) from public.bookings b
    ) else null end,
    'driver_metrics', case when v_driver_access then (
      select jsonb_build_object(
        'total', count(*),
        'online', count(*) filter (where d.online = true),
        'offline', count(*) filter (where d.online = false),
        'pending_approval', count(*) filter (where d.verification_status = 'pending')
      ) from public.driver_profiles d
    ) else null end,
    'hotel_metrics', case when v_hotel_access then (
      select jsonb_build_object(
        'total', count(*),
        'pending_approval', count(*) filter (where h.approval_status = 'pending')
      ) from public.hotels h
    ) else null end,
    'parcel_metrics', case when v_booking_access then (
      select jsonb_build_object('total', count(*)) from public.parcel_bookings
    ) else null end,
    'sharing_metrics', case when v_booking_access then (
      select jsonb_build_object(
        'total_bookings', (select count(*) from public.shared_taxi_bookings),
        'pending_bookings', (select count(*) from public.shared_taxi_bookings where lower(coalesce(status,'')) = 'pending'),
        'total_trips', (select count(*) from public.shared_taxi_trips),
        'active_trips', (select count(*) from public.shared_taxi_trips where lower(coalesce(status,'')) not in ('completed','cancelled','rejected')),
        'available_seats', (select coalesce(sum(available_seats),0) from public.shared_taxi_trips where lower(coalesce(status,'')) not in ('completed','cancelled','rejected'))
      )
    ) else null end,
    'complaint_metrics', case when v_complaint_access then (
      select jsonb_build_object(
        'open', count(*) filter (where lower(coalesce(c.status,'')) not in ('resolved','closed'))
      ) from public.complaints c
    ) else null end,
    'finance_metrics', case when v_finance_access then (
      select jsonb_build_object(
        'paid_booking_amount_today', coalesce((
          select sum(p.amount) from public.payments p
          where p.status = 'paid' and p.created_at >= v_day_start and p.created_at < v_day_end
        ), 0),
        'paid_subscription_amount_today', coalesce((
          select sum(sp.amount_inr) from public.subscription_payments sp
          where sp.status = 'paid' and sp.paid_at >= v_day_start and sp.paid_at < v_day_end
        ), 0)
      )
    ) else null end,
    'data_gaps', jsonb_build_object(
      'sos_incident_table_available', to_regclass('public.sos_incidents') is not null,
      'document_expiry_dates_available',
        exists (select 1 from information_schema.columns where table_schema='public' and table_name='driver_documents' and column_name='expires_on')
        and exists (select 1 from information_schema.columns where table_schema='public' and table_name='hotel_documents' and column_name='expires_on')
        and exists (select 1 from information_schema.columns where table_schema='public' and table_name='tour_operator_documents' and column_name='expires_on')
    )
  ) into v_result;

  return v_result;
end;
$$;

revoke all on function public.admin_get_dashboard_summary() from public, anon;
grant execute on function public.admin_get_dashboard_summary() to authenticated;

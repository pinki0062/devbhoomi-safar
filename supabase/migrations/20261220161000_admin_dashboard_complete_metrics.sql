-- Expand the live Admin dashboard summary using existing business tables only.
-- Source-only migration; production application requires separate approval.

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
  v_reports_access boolean := private.admin_has_permission('reports');
  v_tour_access boolean := private.admin_has_permission('tourism_management')
    or private.admin_has_permission('booking_management');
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
    'customer_metrics', case when v_reports_access then (
      select jsonb_build_object(
        'total', count(*),
        'active', count(*) filter (where p.account_status = 'active'),
        'blocked', count(*) filter (where p.account_status = 'blocked'),
        'suspended', count(*) filter (where p.account_status = 'suspended')
      )
      from public.profiles p
      where exists (select 1 from public.user_roles ur where ur.user_id = p.id and ur.role = 'customer')
    ) else null end,
    'booking_metrics', case when v_booking_access then (
      select jsonb_build_object(
        'total', count(*),
        'today', count(*) filter (where b.created_at >= v_day_start and b.created_at < v_day_end),
        'pending', count(*) filter (where b.status = 'pending'),
        'active', count(*) filter (where b.status in ('accepted','driver_arriving','ongoing')),
        'completed', count(*) filter (where b.status = 'completed'),
        'cancelled', count(*) filter (where b.status = 'cancelled'),
        'stuck_pending_over_15m', count(*) filter (
          where b.status = 'pending' and b.created_at < now() - interval '15 minutes'
        )
      ) from public.bookings b
    ) else null end,
    'driver_metrics', case when v_driver_access then (
      select jsonb_build_object(
        'total', count(*),
        'approved', count(*) filter (where d.verification_status = 'approved'),
        'pending_approval', count(*) filter (where d.verification_status = 'pending'),
        'rejected', count(*) filter (where d.verification_status = 'rejected'),
        'suspended', count(*) filter (where d.verification_status = 'suspended'),
        'online', count(*) filter (where d.online = true),
        'offline', count(*) filter (where d.online = false)
      ) from public.driver_profiles d
    ) else null end,
    'hotel_metrics', case when v_hotel_access then (
      select jsonb_build_object(
        'total', count(*),
        'approved', count(*) filter (where h.approval_status = 'approved'),
        'pending_approval', count(*) filter (where h.approval_status = 'pending'),
        'rejected', count(*) filter (where h.approval_status = 'rejected'),
        'suspended', count(*) filter (where h.approval_status = 'suspended')
      ) from public.hotels h
    ) else null end,
    'parcel_metrics', case when v_booking_access then (
      select jsonb_build_object(
        'total', count(*),
        'pending', count(*) filter (where lower(coalesce(pb.status,'')) = 'pending')
      ) from public.parcel_bookings pb
    ) else null end,
    'tour_package_metrics', case when v_tour_access then (
      select jsonb_build_object(
        'total', count(*),
        'active', count(*) filter (where tp.active = true and tp.approval_status = 'approved'),
        'pending_approval', count(*) filter (where tp.approval_status = 'pending'),
        'inactive', count(*) filter (where tp.active = false)
      ) from public.tour_packages tp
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
        'total', count(*),
        'open', count(*) filter (where lower(coalesce(c.status,'')) not in ('resolved','closed')),
        'resolved', count(*) filter (where lower(coalesce(c.status,'')) in ('resolved','closed'))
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
        ), 0),
        'pending_payment_count', (
          select count(*) from public.payments p where lower(coalesce(p.status,'')) = 'pending'
        ),
        'failed_payment_count', (
          select count(*) from public.payments p where lower(coalesce(p.status,'')) = 'failed'
        )
      )
    ) else null end,
    'recent_activities', case when public.is_devboomi_owner() then (
      select coalesce(jsonb_agg(jsonb_build_object(
        'action', recent.action,
        'target_type', recent.target_type,
        'target_id', recent.target_id,
        'actor_id', recent.actor_id,
        'actor_name', actor.full_name,
        'created_at', recent.created_at,
        'metadata', recent.metadata
      ) order by recent.created_at desc), '[]'::jsonb)
      from (
        select al.action, al.target_type, al.target_id, al.actor_id, al.created_at, al.metadata
        from public.audit_logs al
        order by al.created_at desc
        limit 8
      ) recent
      left join public.profiles actor on actor.id = recent.actor_id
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

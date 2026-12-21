-- Expand the Admin OTP verification report with provider and method breakdowns.
create or replace function public.admin_get_otp_verification_report()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_result jsonb;
begin
  if not public.admin_has_permission('reports') then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'requests', jsonb_build_object(
      'total', count(*),
      'pending', count(*) filter (where status = 'pending'),
      'verified', count(*) filter (where status = 'verified'),
      'expired', count(*) filter (where status = 'expired')
    )
  ) into v_result from public.nacaller_verifications;
  v_result := v_result || jsonb_build_object(
    'events', coalesce((
      select jsonb_build_object(
        'total', count(*),
        'failed', count(*) filter (where event_type in ('provider_failed','wrong_code','wrong_otp','rate_limited','consume_failed') or coalesce(provider_status,0) >= 400),
        'verified', count(*) filter (where event_type = 'verified'),
        'expired', count(*) filter (where event_type = 'expired'),
        'wrong_otp', count(*) filter (where event_type in ('wrong_code','wrong_otp')),
        'provider_failures', count(*) filter (where event_type = 'provider_failed' or coalesce(provider_status,0) >= 400),
        'http_402', count(*) filter (where provider_status = 402),
        'missed_call', count(*) filter (where lower(coalesce(method,'')) in ('missed_call','missed-call','missed call')),
        'voice', count(*) filter (where lower(coalesce(method,'')) in ('voice','voice_call','voice-call','voice call')),
        'by_method', coalesce((
          select jsonb_object_agg(method_key, method_count)
          from (select coalesce(nullif(lower(method),''),'unknown') as method_key, count(*) as method_count from public.otp_verification_events group by coalesce(nullif(lower(method),''),'unknown')) method_rows
        ), '{}'::jsonb),
        'recent', coalesce((
          select jsonb_agg(jsonb_build_object('method',method,'event_type',event_type,'provider_status',provider_status,'created_at',created_at) order by created_at desc)
          from (select method,event_type,provider_status,created_at from public.otp_verification_events order by created_at desc limit 50) recent_rows
        ), '[]'::jsonb)
      ) from public.otp_verification_events
    ), '{}'::jsonb)
  );
  return v_result;
end;
$function$;

-- Restrict report execution to authenticated sessions; the function also
-- enforces the reports permission internally.
REVOKE ALL ON FUNCTION public.admin_get_otp_verification_report() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_otp_verification_report() TO authenticated;

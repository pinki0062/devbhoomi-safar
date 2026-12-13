-- Owner-only audit log reader. No direct table access is granted to operators.
create or replace function public.owner_list_audit_logs(p_limit integer default 200)
returns table(
  log_id uuid,
  actor_id uuid,
  actor_name text,
  action text,
  target_type text,
  target_id uuid,
  metadata jsonb,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $function$
begin
  if auth.uid() is null or not public.is_devboomi_owner() then
    raise exception 'Only Owner can view audit logs';
  end if;
  return query
  select al.id, al.actor_id, coalesce(pr.full_name, 'Unknown user'),
         al.action, al.target_type, al.target_id, al.metadata, al.created_at
  from public.audit_logs al
  left join public.profiles pr on pr.id = al.actor_id
  order by al.created_at desc
  limit greatest(1, least(coalesce(p_limit, 200), 500));
end;
$function$;

revoke all on function public.owner_list_audit_logs(integer) from public, anon;
grant execute on function public.owner_list_audit_logs(integer) to authenticated;

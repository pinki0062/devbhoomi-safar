-- Devbhoomi Safar remote app settings (v374).
-- Small content/visibility changes can be delivered from Supabase without an APK.
-- This is deliberately NOT a remote-code or arbitrary UI-config mechanism.

create table if not exists public.remote_app_settings (
  setting_key text primary key,
  setting_value jsonb not null,
  public_visible boolean not null default true,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now(),
  constraint remote_app_settings_key_check
    check (setting_key in (
      'home_announcement',
      'home_banner_text',
      'support_contact',
      'maintenance_notice',
      'feature_visibility'
    )),
  constraint remote_app_settings_value_object
    check (jsonb_typeof(setting_value) = 'object')
);

alter table public.remote_app_settings enable row level security;
revoke all on public.remote_app_settings from anon, authenticated;
grant select, insert, update, delete on public.remote_app_settings to service_role;

create or replace function public.get_remote_app_settings()
returns table(setting_key text, setting_value jsonb, updated_at timestamptz)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select s.setting_key, s.setting_value, s.updated_at
  from public.remote_app_settings s
  where s.public_visible = true;
$$;

create or replace function public.admin_upsert_remote_app_setting(
  p_setting_key text,
  p_setting_value jsonb,
  p_public_visible boolean default true
) returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or not public.is_devboomi_owner() then
    raise exception 'Only the Devbhoomi Safar Owner can change remote app settings'
      using errcode = '42501';
  end if;
  if p_setting_key not in (
    'home_announcement',
    'home_banner_text',
    'support_contact',
    'maintenance_notice',
    'feature_visibility'
  ) then
    raise exception 'Unsupported remote setting key';
  end if;
  if p_setting_value is null or jsonb_typeof(p_setting_value) <> 'object'
     or octet_length(p_setting_value::text) > 10000 then
    raise exception 'Setting value must be a JSON object under 10 KB';
  end if;

  insert into public.remote_app_settings(setting_key, setting_value, public_visible, updated_by, updated_at)
  values (p_setting_key, p_setting_value, coalesce(p_public_visible, true), auth.uid(), now())
  on conflict (setting_key) do update set
    setting_value = excluded.setting_value,
    public_visible = excluded.public_visible,
    updated_by = excluded.updated_by,
    updated_at = now();

  insert into public.audit_logs(actor_id, action, target_type, target_id, metadata)
  values (
    auth.uid(),
    'remote_app_setting_updated',
    'remote_app_setting',
    null,
    jsonb_build_object('setting_key', p_setting_key, 'public_visible', coalesce(p_public_visible, true))
  );
  return true;
end;
$$;

revoke all on function public.get_remote_app_settings() from public;
revoke all on function public.admin_upsert_remote_app_setting(text, jsonb, boolean) from public, anon;
grant execute on function public.get_remote_app_settings() to anon, authenticated;
grant execute on function public.admin_upsert_remote_app_setting(text, jsonb, boolean) to authenticated;

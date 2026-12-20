-- Owner-only bilingual partner rules/declaration management.
-- Reuses partner_declaration_documents; no duplicate rules table is created.
create unique index if not exists partner_declaration_documents_partner_version_uidx
  on public.partner_declaration_documents (partner_type, version);

create or replace function public.owner_list_partner_declaration_documents()
returns setof public.partner_declaration_documents
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or not public.is_devboomi_owner() then
    raise exception 'Only Admin Owner can manage partner rules' using errcode = '42501';
  end if;
  return query
    select d.*
    from public.partner_declaration_documents d
    order by d.partner_type, d.active desc, d.created_at desc;
end;
$$;

create or replace function public.owner_save_partner_declaration_document(
  p_partner_type text,
  p_version text,
  p_title_hi text,
  p_body_hi text,
  p_title_en text,
  p_body_en text,
  p_active boolean default false
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_partner_type text := lower(trim(coalesce(p_partner_type,'')));
  v_version text := trim(coalesce(p_version,''));
begin
  if auth.uid() is null or not public.is_devboomi_owner() then
    raise exception 'Only Admin Owner can manage partner rules' using errcode = '42501';
  end if;
  if v_partner_type not in ('driver','hotel_owner','vehicle_owner') then
    raise exception 'Invalid partner type' using errcode = '22023';
  end if;
  if v_version = '' or length(v_version) > 64 then
    raise exception 'A valid rule version is required' using errcode = '22023';
  end if;
  if length(trim(coalesce(p_title_hi,''))) = 0 or length(trim(coalesce(p_body_hi,''))) = 0
     or length(trim(coalesce(p_title_en,''))) = 0 or length(trim(coalesce(p_body_en,''))) = 0 then
    raise exception 'Hindi and English title and rule text are required' using errcode = '22023';
  end if;
  if length(p_body_hi) > 20000 or length(p_body_en) > 20000 then
    raise exception 'Rule text is too long' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtext('partner_rules:' || v_partner_type));

  if coalesce(p_active,false) then
    update public.partner_declaration_documents
       set active = false
     where partner_type = v_partner_type and active = true and version <> v_version;
  end if;

  if exists (
    select 1 from public.partner_declaration_documents d
    where d.partner_type = v_partner_type and d.version = v_version
  ) then
    raise exception 'Rule versions are immutable; create a new version instead' using errcode = '23505';
  end if;

  insert into public.partner_declaration_documents
    (partner_type, version, title_hi, body_hi, title_en, body_en, active)
  values
    (v_partner_type, v_version, trim(p_title_hi), p_body_hi, trim(p_title_en), p_body_en, coalesce(p_active,false));

  insert into public.audit_logs (actor_id, action, target_type, metadata)
  values (
    auth.uid(),
    case when coalesce(p_active,false) then 'partner_rules_published' else 'partner_rules_saved' end,
    'partner_declaration_document',
    jsonb_build_object('partner_type',v_partner_type,'version',v_version,'active',coalesce(p_active,false))
  );
end;
$$;

revoke all on function public.owner_list_partner_declaration_documents() from public, anon;
revoke all on function public.owner_save_partner_declaration_document(text,text,text,text,text,text,boolean) from public, anon;
grant execute on function public.owner_list_partner_declaration_documents() to authenticated;
grant execute on function public.owner_save_partner_declaration_document(text,text,text,text,text,text,boolean) to authenticated;

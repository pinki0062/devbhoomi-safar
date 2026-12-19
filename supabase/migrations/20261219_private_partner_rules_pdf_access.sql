-- Private Driver / Hotel Owner rules PDF access.
-- This migration is branch-only until explicitly reviewed and applied.
begin;

update public.partner_declaration_documents
set version = '2026-12-19-v2',
    title_hi = 'नियमावली एवं स्व-घोषणा',
    title_en = 'Partner Rules and Declaration',
    body_hi = 'मैंने देवभूमि सफर की नियमावली पढ़ ली है और उसमें दिए गए सभी नियमों एवं शर्तों का पालन करने के लिए सहमत हूँ।',
    body_en = 'I have read the Devbhoomi Safar rules and agree to follow all applicable rules and regulations.'
where partner_type in ('driver','hotel_owner') and active = true;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('partner-rules-private','partner-rules-private',false,10485760,array['application/pdf'])
on conflict (id) do update
set public = false, file_size_limit = 10485760, allowed_mime_types = array['application/pdf'];

drop policy if exists partner_rules_pdf_read_authorized on storage.objects;
create policy partner_rules_pdf_read_authorized
on storage.objects for select to authenticated
using (
  bucket_id = 'partner-rules-private'
  and (
    exists (
      select 1 from public.admin_accounts aa
      where aa.user_id = auth.uid() and aa.active = true
    )
    or exists (
      select 1
      from public.partner_self_declarations a
      join public.partner_declaration_documents d
        on d.partner_type = a.partner_type
       and d.version = a.document_version
       and d.active = true
      where a.user_id = auth.uid()
        and a.partner_type in ('driver','hotel_owner')
        and a.document_version = '2026-12-19-v2'
    )
  )
);

drop policy if exists partner_rules_pdf_admin_upload on storage.objects;
create policy partner_rules_pdf_admin_upload
on storage.objects for insert to authenticated
with check (
  bucket_id = 'partner-rules-private'
  and exists (
    select 1 from public.admin_accounts aa
    where aa.user_id = auth.uid() and aa.active = true
  )
);

drop policy if exists partner_rules_pdf_admin_update on storage.objects;
create policy partner_rules_pdf_admin_update
on storage.objects for update to authenticated
using (
  bucket_id = 'partner-rules-private'
  and exists (select 1 from public.admin_accounts aa where aa.user_id = auth.uid() and aa.active = true)
)
with check (
  bucket_id = 'partner-rules-private'
  and exists (select 1 from public.admin_accounts aa where aa.user_id = auth.uid() and aa.active = true)
);

drop policy if exists partner_rules_pdf_admin_delete on storage.objects;
create policy partner_rules_pdf_admin_delete
on storage.objects for delete to authenticated
using (
  bucket_id = 'partner-rules-private'
  and exists (select 1 from public.admin_accounts aa where aa.user_id = auth.uid() and aa.active = true)
);

commit;

-- Allow the trusted NaCaller Edge Function service client to persist and
-- inspect verification challenges. No anon/authenticated access is granted.
grant select, insert, update
on table public.nacaller_verifications
to service_role;

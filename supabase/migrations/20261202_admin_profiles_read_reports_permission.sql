-- Allow the Admin User List to read profile rows only for admins with
-- the same reports permission already required by the app's Users menu.
-- Ordinary authenticated users retain access only to their own profile.
create policy "Devboomi admins with reports permission view profiles"
on public.profiles
for select
to authenticated
using (private.admin_has_permission('reports'));

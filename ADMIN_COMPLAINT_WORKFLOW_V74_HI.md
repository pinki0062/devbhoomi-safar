# Admin Complaint Workflow v74

- Admin complaints list now reads through `admin_list_complaints()` RPC rather than direct table access.
- Both list and status update enforce the `complaints` permission on the server.
- Admin can set a complaint to pending, in_progress, resolved, rejected, or closed.
- Moving a complaint to `in_progress` assigns it to the acting Admin.
- Every status change writes an audit log with old and new status.
- Frontend now refreshes the list after a status change.

Live Supabase migration applied: `admin_complaint_management_workflow_v74`.
JavaScript syntax checked with `node --check` for `App.js` and `src/services/backend.js`.
No customer complaint records were created or changed during verification.

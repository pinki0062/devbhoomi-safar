# Devbhoomi Safar – Tour Operator, Parcel, Complaints और Audit Logs Review v156

तारीख: 01 दिसंबर 2026
आधार: v155 source ZIP + live Supabase read-only inspection

## Scope और live data
- tour_operator_profiles: 0 (pending 0, approved 0)
- tour_operator_documents: 0 (pending 0, approved 0)
- parcel_bookings: 0 (pending 0, delivered 0)
- complaints: 0 (open/pending 0, resolved 0)
- audit_logs: 1 record
- Tour Operator document bucket `tour-operator-documents`: private; 10 MB limit; PDF/JPEG/PNG/WEBP allowed.
- पाँचों संबंधित tables में RLS enabled है.

## Verified positive controls
- Tour Operator profile/doc read and status RPCs require `tour_operator_verification`.
- Parcel admin list/update RPCs require `booking_management`.
- Complaint list/update RPCs require `complaints`.
- Audit log listing RPC requires Owner (`is_devboomi_owner()`).
- All reviewed RPCs: anon EXECUTE=false; authenticated EXECUTE=true; authorization checks are inside functions.
- Tour Operator document uploads are owner-scoped; admin document read/update requires tour_operator_verification. Storage bucket is private and signed preview URL is 15 minutes.
- Tour Operator status/document status changes, parcel status changes, complaint status changes write audit log records.

## Findings / blockers
1. **High – Tour Operator can be approved without required approved documents.** `admin_set_tour_operator_status` only validates the requested status and permission. It does not check mandatory document types, whether they are approved, or whether a tourism certificate is current. App.js also shows Approve Operator at all times in the pending list. Recommend server-side mandatory-document policy and UI readiness checklist before approval. No live rows exist to exercise this workflow.
2. **Medium – Parcel status transitions are unrestricted.** `admin_update_parcel_booking` validates status is one of the allowed values and price is non-negative, but permits any transition (for example pending directly to delivered or cancelled back to accepted). It also allows `quoted` without requiring a quote amount. Recommend explicit transition matrix and requiring a non-null quote for `quoted`/`accepted` as appropriate. No parcel records exist.
3. **Medium – Complaint initial status mismatch.** New complaint rows default to `open`, while the Admin UI status buttons use `pending`, `in_progress`, `resolved`, `rejected`, `closed`. The RPC permits pending but not open as an action target. The UI can display `open` initially, but there is no explicit Open status control. Recommend consistent canonical status set and mapping.
4. **Low – Audit log visibility intentionally Owner-only.** This matches the Owner-only menu and RPC. Audit log currently contains one record; no live sample exists to verify all workflow events end-to-end.

## Not changed
Read-only audit only. No live data, permissions, booking statuses, complaints, operator records, storage objects, or policies changed. No test bookings or user test flows were created, per user's instruction.

## Next recommended fixes
- First add server-side Tour Operator approval prerequisites and show missing/rejected document checklist.
- Then add parcel transition validation + quote requirement.
- Align complaint status default/UI/RPC to one canonical set.
- After code fixes, create a fresh full ZIP and run static checks. Device E2E remains deferred until app completion.

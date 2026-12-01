# Devbhoomi Safar – Tour Operator, Parcel, Complaints और Audit Logs Review v156

तारीख: 01 दिसंबर 2026
आधार: v155 source ZIP + live Supabase read-only inspection

## Live data
- tour_operator_profiles: 0 (pending 0, approved 0)
- tour_operator_documents: 0 (pending 0, approved 0)
- parcel_bookings: 0 (pending 0, delivered 0)
- complaints: 0 (open/pending 0, resolved 0)
- audit_logs: 1 record
- Tour Operator document bucket private; 10 MB limit; PDF/JPEG/PNG/WEBP.
- सभी पाँच संबंधित tables में RLS enabled.

## Verified controls
- Tour Operator RPCs require tour_operator_verification.
- Parcel RPCs require booking_management.
- Complaint RPCs require complaints.
- Audit listing RPC Owner-only.
- All reviewed RPCs anon EXECUTE=false; authenticated EXECUTE=true with internal authorization.
- Tour Operator docs owner-scoped; Admin review permission-scoped; signed preview URL 15 minutes.
- Tour Operator status/doc, parcel status, complaint status changes create audit entries.

## Findings
1. HIGH: `admin_set_tour_operator_status` allows approval without checking mandatory document types, approval state, or current tourism certificate. UI exposes Approve Operator regardless of document readiness. Add server-side prerequisites + UI checklist.
2. MEDIUM: Parcel RPC permits arbitrary status transitions and `quoted` without requiring a quote. Add transition matrix and quote validation.
3. MEDIUM: Complaint default is `open`, while Admin UI/RPC action choices use pending/in_progress/resolved/rejected/closed. Align canonical statuses.
4. LOW: Audit logs Owner-only, consistent with UI/RPC. Only one audit row exists, so no E2E evidence.

Read-only audit only. No live data, permissions, records, storage objects, or policies changed. No test bookings or test-user flows created.

Next: fix Tour Operator approval prerequisites, parcel transitions/quote requirement, and complaint status alignment; then static checks and ZIP. Device E2E deferred until app completion.
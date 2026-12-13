# Devbhoomi Safar v105 — Driver Review Reason Update

v105 में Driver Profile, Driver Documents और Vehicle rejection के लिए Admin द्वारा कारण दर्ज करना अनिवार्य किया गया है। Driver को अपने panel में कारण दिखाई देता है ताकि वह सही जानकारी/दस्तावेज़ फिर जमा कर सके।

- Supabase migration: `20261130235930_driver_review_rejection_notes_v105.sql`
- तीनों Admin review RPC में rejection reason required.
- Approval checklist में latest document status तथा review notes.
- Admin UI: Driver, Document और Vehicle rejection reason inputs.
- Driver UI: rejection notes visible.
- Approved Driver की required document resubmission पर Pending/Offline guard पहले की तरह सुरक्षित.
- Hotel module untouched.

See `DRIVER_REJECTION_REASON_RESUBMISSION_V105_HI.md` for details.

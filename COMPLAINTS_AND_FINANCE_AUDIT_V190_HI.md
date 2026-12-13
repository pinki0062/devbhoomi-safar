# Devbhoomi Safar — Complaints & Finance Audit v190

## लागू किया गया सुधार
- Live Supabase migration `complaint_submission_status_alignment` सफलतापूर्वक लागू।
- शिकायत table का default status `pending` था और Admin status workflow भी `pending`, `in_progress`, `resolved`, `rejected`, `closed` उपयोग करता है।
- पुरानी INSERT RLS policy `status = 'open'` मांग रही थी। इस mismatch से सामान्य शिकायत insert असफल हो सकता था।
- नई policy अब authenticated user को केवल अपने नाम से, `pending` status में, unassigned शिकायत submit करने देती है। Subject 1–160 और description 1–4000 characters validate होते हैं।
- `src/services/backend.js` में trim + client-side validation और explicit `pending` status जोड़ा गया। Server RLS भी समान सीमाएँ लागू करता है।

## Finance / Payout की वास्तविक स्थिति
- Admin Finance UI में Partner Security Balance, Deposit, Penalty और outstanding penalty ledger मौजूद है।
- Payment Gateway UI transaction history केवल trusted server/webhook records दिखाती है।
- `payment_transactions` में इस audit समय 0 rows हैं; gateway provider/secret/webhook अभी configured नहीं।
- `partner_financial_ledger` में इस audit समय 0 rows थे।
- `apply_partner_penalty_to_payout` penalty recovery गणना/ledger workflow है; अलग payout/settlement table या बैंक transfer integration नहीं मिला। इसलिए इसे वास्तविक payout execution नहीं माना जा सकता।
- Admin UI में payout recovery capability को bank settlement या commission payout के रूप में प्रस्तुत नहीं करना चाहिए।

## Support / Complaints स्थिति
- Customer/partner complaint submission uses `complaints` table; users can read their own complaints.
- Admin list/status updates are protected by `complaints` permission and write audit log.
- Hotel has a dedicated support thread/chat flow; driver/customer generic complaint flow exists.
- Device-level end-to-end test अभी नहीं हुआ क्योंकि authenticated test accounts और device session उपलब्ध नहीं हैं।

## अभी बाकी
- Real payment provider onboarding, server-side secret storage, verified webhook, refunds and settlement.
- Explicit commission rules and payout batch/statement model.
- Authenticated device E2E tests for complaint submit, admin status update and partner visibility.

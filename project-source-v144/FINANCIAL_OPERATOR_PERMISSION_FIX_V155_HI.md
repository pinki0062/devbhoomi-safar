# Devbhoomi Safar – Financial Management Operator Permission Fix v155

01 दिसंबर 2026

- Financial Management UI permission gating corrected: finance Operator sees penalty action; security_deposit_manage-only Operator gets report/ledger read-only; Deposit Settings and Deposit Verification remain Owner-only.
- Live RLS policies on partner_financial_ledger and partner_security_accounts now allow self OR security_deposit_manage OR finance.
- Verified RLS policy definitions. Financial summary/ledger/penalty/deposit RPCs anon EXECUTE=false and authenticated EXECUTE=true. Four-argument deposit settings RPC anon=false/authenticated=true with Owner check inside. Legacy three-argument overload remains non-executable for authenticated and anon; not dropped.
- No permission assigned to existing Operator; no deposit/penalty/payout/ledger/payment records changed. No E2E tests as requested.
- App.js JSX parser unavailable in source archive; backend.js and index.js node syntax checks pass; ZIP integrity passes.
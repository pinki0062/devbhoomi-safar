# Devbhoomi Safar – Admin Finance, Deposit, Tour Operator और Audit Log Review v154

तारीख: 01 दिसंबर 2026. यह live Supabase read-only audit और v153 archive source inspection पर आधारित है। कोई live data, permission assignment या payment record बदला नहीं गया।

## Live data स्थिति
- `partner_security_settings`: enabled=false; driver, hotel owner, vehicle owner amounts सभी ₹0.00.
- `partner_security_accounts`: 0 rows.
- `partner_financial_ledger`: table मौजूद; अभी कोई partner financial activity rows नहीं मिलीं (summary में 0 accounts).
- `tour_operator_profiles`: 0; `tour_operator_documents`: 0.
- `complaints`: 0.
- `audit_logs`: 1 row; action `service_area_terrain_approved_mapping_applied`.
- `payment_transactions`: 0; `payments`: 0.
- Payment gateway provider `none`, environment `test`, status `not_connected`; secret_configured=false; webhook_configured=false. Payment integration अभी deferred है.

## Findings
1. Admin UI financialManagement menu `finance` OR `security_deposit_manage` वाले Operator को दिखता है. लेकिन submit path तीन अलग RPCs call करता है:
   - `admin_apply_partner_penalty` केवल `finance` permission माँगता है.
   - `admin_set_security_deposit_settings` केवल active Admin Owner माँगता है.
   - `admin_record_partner_security_deposit` केवल active Admin Owner माँगता है.
   इसलिए `security_deposit_manage` मात्र वाले Operator को menu दिखेगा, लेकिन penalty, settings या deposit verification पर permission error आएगा. UI/backend permission contract mismatch.
2. `admin_get_partner_financial_ledger` और `admin_get_partner_financial_summary` finance OR security_deposit_manage स्वीकारते हैं. लेकिन `partner_financial_ledger` और `partner_security_accounts` direct SELECT RLS policies में admin access केवल security_deposit_manage को है. Direct table access करने वाले finance-only UI/queries fail कर सकते हैं; RPC path सुरक्षित रूप से scoped है.
3. `admin_record_partner_security_deposit` Owner-only है और amount को current enabled settings से exact match कराता है; payment reference आवश्यक है. सुरक्षा के लिहाज से strict, पर operator menu से mismatch.
4. `admin_set_security_deposit_settings` का पुराना 3-argument overload authenticated EXECUTE नहीं रखता; current App.js 4-argument overload call करता है, जो Owner-only है. पुराना overload cleanup candidate.
5. `admin_apply_partner_penalty` finance permission check, positive amount, reason >=8 chars, partner existence, security balance lock/debit, outstanding penalty ledger, audit log और notification करता है. Payout recovery functions भी finance permission check और duplicate payout-reference guard लगाते हैं.
6. Tour Operator profile/document list and status RPCs `tour_operator_verification` check करते हैं; documents are owner-scoped on upload/read and Admin scoped for review. Live tables empty, इसलिए workflow runtime not proven.
7. `owner_list_audit_logs` केवल Owner check करता है; Admin audit table RLS भी Owner-only है. Owner-only design consistent.

## निष्कर्ष / अगले सुधार
- FinancialManagement UI को operation-wise capability gating दें: finance-only penalty, Owner-only settings/deposit verification, finance/security-deposit read reports. या product decision लेकर operator permission model स्पष्ट करें.
- Finance-only operators के लिए ledger direct RLS policy की जरूरत हो तो carefully add करें; अभी RPC route उपलब्ध है.
- पुराने 3-arg security settings overload को review करके retire करें.
- Tour Operator onboarding, document review, audit log तथा financial workflow की authenticated E2E जाँच बाद में करें; अभी user ने testing रोक रखी है.
- Payment Gateway को अंत तक deferred रखें.

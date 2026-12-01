# Devbhoomi Safar – Admin Finance, Deposit, Tour Operator और Audit Log Review v154

तारीख: 01 दिसंबर 2026. यह live Supabase read-only audit और v153 archive source inspection पर आधारित है। कोई live data, permission assignment या payment record बदला नहीं गया।

## Live data स्थिति
- partner_security_settings: enabled=false; driver, hotel owner, vehicle owner amounts सभी ₹0.00.
- partner_security_accounts: 0 rows.
- tour_operator_profiles: 0; tour_operator_documents: 0.
- complaints: 0; audit_logs: 1 row (service_area_terrain_approved_mapping_applied).
- payment_transactions: 0; payments: 0.
- Payment gateway provider none, test, not_connected; secret_configured=false; webhook_configured=false.

## Findings
1. Admin UI financialManagement menu finance OR security_deposit_manage वाले Operator को दिखता है. लेकिन admin_apply_partner_penalty केवल finance permission माँगता है; admin_set_security_deposit_settings और admin_record_partner_security_deposit केवल active Admin Owner माँगते हैं. इसलिए security_deposit_manage मात्र वाले Operator को menu दिखेगा, लेकिन actions पर permission error आएगा. UI/backend permission mismatch.
2. admin_get_partner_financial_ledger और admin_get_partner_financial_summary finance OR security_deposit_manage स्वीकारते हैं. लेकिन partner_financial_ledger और partner_security_accounts direct SELECT RLS policies में Admin access केवल security_deposit_manage को है. RPC route scoped है; direct finance-only table reads fail हो सकते हैं.
3. admin_record_partner_security_deposit Owner-only है और amount current enabled settings से exact match कराता है; payment reference आवश्यक.
4. admin_set_security_deposit_settings का पुराना 3-argument overload authenticated EXECUTE नहीं रखता; App.js 4-argument overload call करता है, जो Owner-only है. पुराना overload cleanup candidate.
5. admin_apply_partner_penalty में finance permission, positive amount, reason >=8 chars, partner existence, locked balance debit, outstanding ledger, audit log और notification हैं. Payout recovery में duplicate payout reference guard है.
6. Tour Operator profile/document RPCs tour_operator_verification permission check करते हैं; docs owner-scoped upload/read and admin scoped review. Tables empty, इसलिए runtime workflow अभी proven नहीं.
7. owner_list_audit_logs और audit_logs RLS केवल Owner को अनुमति देते हैं; यह consistent Owner-only design है.

## अगला सुधार
- FinancialManagement UI को operation-wise capability gating दें: finance-only penalty, Owner-only settings/deposit verification, finance/security-deposit read reports. या operator permission model स्पष्ट करें.
- Finance-only operators के लिए direct ledger RLS policy की जरूरत हो तो carefully add करें; RPC path उपलब्ध है.
- पुराने 3-arg security settings overload को review करके retire करें.
- Tour Operator onboarding, document review, audit log तथा financial workflow की authenticated E2E जाँच बाद में करें; अभी user ने testing रोक रखी है.
- Payment Gateway अंत तक deferred रखें.
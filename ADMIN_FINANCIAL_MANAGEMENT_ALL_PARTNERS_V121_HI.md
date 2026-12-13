# Devbhoomi Safar v121 — Admin Financial Management (Hindi)

## Scope
Security Deposit और Penalty तीन अलग partner categories के लिए हैं:
1. `driver`
2. `hotel_owner`
3. `vehicle_owner` (अलग Car/Vehicle Owner; `vehicles.owner_id` से जोड़ा जाता है)

एक ही व्यक्ति कई प्रकार का partner हो सकता है। इसलिए `partner_security_accounts` की Primary Key अब `(user_id, partner_type)` है और प्रत्येक category का balance अलग रखा जाता है।

## Admin Security Deposit Settings
- `partner_security_settings.enabled`
- `driver_amount`
- `hotel_owner_amount`
- `vehicle_owner_amount`

Admin Owner तीनों रकम अलग-अलग सेट करता है। ON होने पर राशि शून्य से अधिक होनी चाहिए। वास्तविक जमा अभी Admin Owner payment reference देखकर verify करता है; automatic gateway collection नहीं है।

## Admin Financial Management
- `admin_get_partner_financial_summary()` — Partner-wise security balance, outstanding penalty, total deposits, penalties और recoveries.
- `admin_get_partner_financial_ledger(type,user,limit,offset)` — अधिकतम 500 entries की paginated ledger history.
- `admin_apply_partner_penalty(...)` — Finance permission वाला Admin कारण सहित penalty दर्ज करता है; पहले Security Deposit debit, बाकी outstanding.
- `apply_partner_penalty_to_payout(...)` — Finance permission वाला Admin payout/settlement से outstanding recovery दर्ज कर सकता है; एक payout reference दो बार process नहीं हो सकता.

## Driver emergency cancellation
Sharing Taxi Driver Emergency cancellation पर Confirmed Bookings के total amount का 70% penalty बनता है। पहले Driver Security Deposit से debit, शेष अगली payout recovery के लिए outstanding. Emergency reason और audit/notification records दर्ज होते हैं। यह flow केवल future scheduled Sharing Trip के लिए है।

## Car / Vehicle Owner
- `vehicles.owner_id` अलग Car Owner account को दर्शाता है; यदि Driver ही मालिक है तो इसे खाली रखा जा सकता है और Driver account लागू होगा।
- Admin pending Vehicle Review में optional Car Owner User ID assign कर सकता है।
- Owner-linked vehicle को Approved/Active करने से पहले, Security Deposit ON होने पर Vehicle Owner का verified deposit आवश्यक है।

## Approval Gates
- Driver approval: Driver category balance बनाम Admin driver amount.
- Hotel approval: Hotel Owner category balance बनाम Admin hotel amount.
- Owner-linked vehicle approval/activation: Vehicle Owner category balance बनाम Admin vehicle owner amount.

## Security
- Financial summary/ledger केवल `finance` या `security_deposit_manage` permission से।
- Deposit verification और settings केवल active Admin Owner से।
- Penalty application Finance permission से और reason mandatory.
- Ledger table direct client writes बंद; changes trusted RPCs के माध्यम से.
- एक ही user के Driver/Hotel/Vehicle Owner balances आपस में mix नहीं होते।

## Migration IDs applied to Supabase
- `admin_financial_management_all_partner_types_v121`
- `partner_penalty_payout_recovery_all_partner_types_v121a`
- `admin_security_settings_and_partner_status_three_roles_v121b`
- `partner_security_financial_ledger_role_isolation_vehicle_owner_v121c`
- `partner_role_specific_security_approval_gates_v121d`
- `admin_assign_vehicle_owner_for_security_deposit_v121e`
- `partner_financial_roles_and_legacy_setting_rpc_lockdown_v121f`

## Limitations / pending integration
- Payment gateway automatic deposit collection/refund is not connected; Admin records actual receipt reference.
- Payout recovery RPC is prepared, but actual bank payout execution must call it from the eventual payout settlement workflow.
- Car Owner must be explicitly assigned to a vehicle by Admin for separate Vehicle Owner deposit; otherwise Driver remains the responsible partner account.
- Admin financial screen shows current summary and latest 200 ledger records; full ledger RPC supports pagination up to 500 per request.
- No fake partner, deposit, penalty or payout records were created during verification.

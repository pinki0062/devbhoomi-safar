# Devbhoomi Safar — v122 Partner Self-Declaration & Registration Gate

## उद्देश्य
Driver, Hotel Owner और Vehicle Owner के लिए registration से पहले role-specific self-declaration पढ़ना और स्वीकार करना अनिवार्य किया गया है। Hindi/English language preference के अनुसार दोनों भाषाओं का अलग, versioned declaration दिखता है। बिना current version स्वीकार किए संबंधित profile/registration insert database trigger द्वारा रोका जाता है।

## तीन अलग घोषणाएँ
- Driver: लागू मोटर वाहन/यातायात नियम, लाइसेंस, परमिट, फिटनेस, बीमा, PUC, सड़क सुरक्षा, यात्री सुरक्षा और Devbhoomi Safar partner policies.
- Hotel Owner: पर्यटन विभाग, स्थानीय निकाय और अन्य सक्षम प्राधिकरणों के लागू लाइसेंस/पंजीकरण/सुरक्षा नियम, अतिथि सुरक्षा, सही दर/सुविधा/उपलब्धता और platform policies.
- Vehicle Owner: पंजीकृत स्वामित्व/अधिकार, RC, permit/fitness/insurance/PUC, सुरक्षित वाहन और platform security/penalty/payment policies.

Declarations are general compliance undertakings, not legal advice and not substitutes for statutory licences or permissions. Exact obligations depend on the business, location and applicable law.

## Driver / Vehicle Owner संबंध
- Vehicle form में “मैं ही मालिक हूँ” या “मालिक कोई दूसरा व्यक्ति है” चुना जा सकता है.
- Same person: user अलग-अलग Driver और Vehicle Owner declarations स्वीकार करता है; `vehicles.owner_id` उसी user से जुड़ता है.
- Different persons: Driver declaration से driver profile/vehicle registration शुरू हो सकता है; vehicle owner ID खाली रहता है. Actual owner अपने account से Vehicle Owner declaration और registration पूरा करता है. Admin बाद में owner account link करता है.
- Vehicle approval/activation तभी संभव है जब linked Vehicle Owner profile Admin-approved हो. Security Deposit ON होने पर संबंधित role का verified deposit भी आवश्यक है.

## Admin
Admin menu में Vehicle Owner Verification जोड़ा गया है. Driver Verification permission वाला Admin pending owner applications देख, approve या reason सहित reject कर सकता है. Deposit enabled होने पर verified Vehicle Owner deposit के बिना approval रोकी जाती है.

## Supabase migrations applied
- `partner_self_declaration_gate_driver_hotel_vehicle_owner_v122`
- `vehicle_owner_registration_profile_and_declaration_gate_v122a`
- `admin_vehicle_owner_verification_and_deposit_gate_v122b`
- `vehicle_owner_profile_self_approval_lockdown_v122c`
- `vehicle_activation_requires_approved_owner_profile_v122d`
- `partner_security_status_all_registered_roles_v122e`
- `separate_driver_and_vehicle_owner_declarations_v122f`

## Verification performed
- Three active Hindi/English declaration documents are present in Supabase (version `2026-11-30-v1`).
- RLS is enabled on declaration documents, acceptance records and vehicle owner profiles.
- Declaration and admin verification RPCs are executable by `authenticated`, not `anon`.
- Registration/vehicle-owner triggers are present.
- App.js and backend.js TypeScript transpile diagnostics: zero syntax errors.
- No test partner, vehicle, deposit or acceptance record was fabricated.

## Remaining validation
Real authenticated Android flow, document review, Admin Owner/Operator permissions, and complete registration-to-deposit-to-vehicle approval E2E test still need to be run with actual test accounts. Do not treat the Expo Snack app as updated by this source ZIP; Snack needs its own source sync/import.

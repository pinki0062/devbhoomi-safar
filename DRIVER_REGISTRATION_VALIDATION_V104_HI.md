# Devbhoomi Safar — Driver Registration Validation v104

## Expo source updates
- Driver Vehicle Category is selected from supported values: scooter, bike, car, auto, taxi.
- Registration number is normalized to uppercase without spaces and checked for a 6–12 character alphanumeric value (example: UK07AB1234).
- Seat count must be a whole number from 1 to 20.
- The app refreshes the driver's vehicle list after successful submission and clearly reports that the vehicle remains Pending until Admin review.
- Backend repeats validation before insert; client-only validation is not trusted.

## Supabase security update
- Replaced the driver vehicle INSERT RLS policy.
- A driver can only insert a vehicle for their own auth.uid(), with active=false and verification_status='pending'.
- This closes a privilege escalation path where a driver could previously attempt to self-insert an `approved` vehicle. The Admin driver approval function checks for an approved vehicle, so the INSERT policy must enforce Pending status.
- Existing Admin approval RPCs continue to set vehicle approval and activation through the authorized review flow.
- Verified live policy: `Drivers can register own pending vehicle`, with check requiring own driver_id, inactive, and pending.

## Existing workflow retained
- OTP-authenticated profile registration.
- Service area selection / Admin assignment.
- Private driver document upload (PDF/JPG/PNG/WEBP, max 10 MB).
- Latest License, RC, Identity document approvals required.
- Vehicle Admin review required.
- Driver can only go Online with approved profile, active approved vehicle and service area.

## Testing / limitations
- App.js and src/services/backend.js TypeScript transpile diagnostics: 0.
- Live Supabase migration applied and INSERT policy verified.
- No real driver or vehicle records were created; current live DB has no driver profiles/vehicles, so full end-to-end driver onboarding cannot be exercised without a real OTP-authenticated driver account and uploaded documents.
- Expo ZIP source is updated; Expo Snack is not automatically published by this ZIP operation.

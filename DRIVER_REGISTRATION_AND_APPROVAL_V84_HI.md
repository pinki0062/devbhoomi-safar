# Devbhoomi Safar v84 — Driver Registration & Approval Flow

## Expo changes
- After driver profile registration, the app now loads active service areas from Supabase and opens the Service Area selection screen immediately.
- Removed an outdated message that claimed service-area selection would be added in a later phase even though the feature already existed.
- Added a three-step driver onboarding explanation: choose service areas, add a vehicle, upload Driving Licence / Vehicle RC / Identity.
- The My Vehicles screen now shows a live approval checklist:
  - Driver profile approval status
  - Selected / Admin-assigned service-area count
  - Latest status of the three required documents
  - Count of active approved vehicles
- Opening Documents now loads the driver's own document statuses automatically; refresh/upload also updates the checklist.

## Supabase audit (live project)
- `driver_profiles`, `vehicles`, and `driver_documents` each had zero rows at audit time; no test/personal driver records were inserted.
- Existing RLS policies allow authenticated drivers to create/read only their own records and upload pending documents.
- `driver-documents` Storage bucket is private, 10 MB maximum, with PDF/JPG/PNG/WEBP MIME restrictions.
- Existing guarded RPCs are present:
  - `driver_list_available_service_areas()`
  - `driver_set_my_service_areas(uuid[])`
  - `driver_set_online(boolean)`
  - `driver_accept_taxi_booking(uuid)`
- Admin approval function already requires the latest Licence, RC, Identity documents and at least one approved vehicle before driver approval.
- Driver cannot go online without approved profile, active approved vehicle and service area; ride acceptance checks approval, online status, vehicle category and pickup service area.

## Database migration
No new SQL migration was needed in v84. The feature uses the existing live RLS policies, private storage bucket, and secured Supabase RPCs. This avoids changing a working permission model without a real schema requirement.

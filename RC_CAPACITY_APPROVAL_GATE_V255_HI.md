# v255 — RC Capacity Approval Gate

- Generic `admin_review_driver_vehicle(..., 'approved', ...)` can no longer approve a vehicle.
- Vehicle approval must go through `admin_verify_driver_vehicle_rc_capacity`.
- That verification RPC requires an Admin-approved RC document and records the Admin-confirmed passenger capacity before activating the vehicle.
- Generic vehicle rejection remains available and retains rejection reason, audit log, and driver notification behavior.
- This is a Supabase migration only; it has **not** been applied to the live Supabase project.
- Native ML Kit OCR is still not integrated or build-tested. No OCR success is claimed.
- Existing Maps, OTP, and GPS source files were not edited.

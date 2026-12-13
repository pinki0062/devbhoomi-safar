# v258 — Latest RC Document Gate

- Admin capacity verification now checks only the driver's latest RC document, ordered by `created_at DESC, id DESC`.
- An older approved RC cannot authorize a vehicle while a newer RC is pending or rejected.
- Audit metadata records the exact RC document ID used for approval.
- The existing activation trigger still independently checks the latest RC status and capacity verification fields.
- Android `versionCode` is 258.

## Verification limits

The migration can be applied to the connected Supabase project, but an authenticated Admin end-to-end vehicle approval test requires a test driver, vehicle, and RC document. The current project has zero vehicle rows and zero RC rows. Native ML Kit OCR is still not integrated; no APK build or device test is claimed.

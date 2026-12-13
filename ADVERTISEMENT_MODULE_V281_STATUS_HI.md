# Devbhoomi Safar v281 — Advertisement Module Patch Status

## Included in this source patch
- Advertisement file allowlist expanded for JPG/JPEG, PNG, WEBP, HEIC/HEIF, BMP, GIF, MP4, MOV, WEBM, 3GP, PDF, DOC, DOCX, TXT, MP3, M4A and WAV.
- Upload MIME is canonicalized from the file extension; meaningful conflicting picker MIME values are rejected.
- Common file signatures are checked before upload to reject renamed/mismatched files.
- Per-file upload size limits: video 50 MB, audio 20 MB, other media 15 MB; database/bucket maximum 50 MB.
- Admin ad picker can select multiple files (up to 12 files for one ad).
- New `advertisement_media` table and admin-checked RPCs attach media metadata to the created ad.
- Existing `ads.image_path` and approval/date workflow are retained for backward compatibility.
- Home ad rotation interval changed from 6 seconds to 20 seconds.
- Android `versionCode` set to 281; package ID remains `com.devboomisafar.app`.

## Not yet complete / not verified
- This patch does not yet implement a batch form for creating four separate ads in one action.
- The Home screen still renders the legacy poster image; native video/audio playback and document open/download UI are not wired.
- GIF rendering behavior must be tested on the target Android device.
- Supabase migration has not been applied to the live project; storage upload and RPC behavior are not live-verified.
- Android APK has not been built or device-tested.
- App-wide Maps, OTP and GPS tests are outside this advertisement-only patch and remain unverified.

## Checks performed
- `app.json` parses as valid JSON.
- `src/services/backend.js` passes `node --check`.
- Source ZIP integrity must be checked after packaging.
